import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { getRecord } from 'lightning/uiRecordApi';
import { loadScript } from 'lightning/platformResourceLoader';

import USER_ID from '@salesforce/user/Id';
import PROFILE_NAME_FIELD from '@salesforce/schema/User.Profile.Name';

import DOCX from '@salesforce/resourceUrl/docx';


import generateAndAttachOrderFormPDF from '@salesforce/apex/NileOrderFormService.generateAndAttachOrderFormPDF';
import saveOrderFormWordFile from '@salesforce/apex/NileOrderFormService.saveOrderFormWordFile';
import getOrderFormData from '@salesforce/apex/NileOrderFormService.getOrderFormData';
import loadOrderFormQuoteData from '@salesforce/apex/NileOrderFormService.loadOrderFormQuoteData';
import getOrderFormFileName from '@salesforce/apex/NileOrderFormService.generateOrderFormFileName';
import getOrderFormAllowedProfiles from '@salesforce/apex/NileOrderFormService.getOrderFormAllowedProfiles';
import getStateMappings from '@salesforce/apex/NileCustomerOrderFormService.getStateMappings';
import getCountryMappings from '@salesforce/apex/NileCustomerOrderFormService.getCountryMappings';

export default class OrderFormCustom extends LightningElement {
    @api recordId;

    isProcessing = false;
    selectedFormat = '';
    currentScreen = 'loading'; // loading | formatSelection | pdf | word
    processingMessage = '';
    successMessage = '';
    showSuccess = false;
    isLoading = false;
    quoteRecord;

    isWordAllowed = false;
    currentUserProfile = '';

    // ---------------------------------------------------------------
    // Wire: current user profile
    // ---------------------------------------------------------------
    @wire(getRecord, { recordId: USER_ID, fields: [PROFILE_NAME_FIELD] })
    userDetails({ error, data }) {
        if (data) {
            this.currentUserProfile = data.fields.Profile.value.fields.Name.value;
            this.checkProfileAccess();
        } else if (error) {
            this.showErrorToast('Error loading user profile', error.body?.message);
            this.currentScreen = 'pdf';
        }
    }

    // ---------------------------------------------------------------
    // Profile gate — same CPQ_Quote__mdt check as the Proposal component
    // ---------------------------------------------------------------
    checkProfileAccess() {
        getOrderFormAllowedProfiles()
            .then(result => {
                if (result) {
                    const allowed = result.split(',').map(p => p.trim());
                    this.isWordAllowed = allowed.includes(this.currentUserProfile);
                }
                this.currentScreen = this.isWordAllowed ? 'formatSelection' : 'pdf';
            })
            .catch(error => {
                this.showErrorToast('Error checking profile access', error.body?.message);
                this.currentScreen = 'pdf';
            });
    }

    // ---------------------------------------------------------------
    // Lifecycle
    // ---------------------------------------------------------------
    async connectedCallback() {
        await loadScript(this, DOCX)
            .then(() => {
                this.loadQuoteRecord();

            })
            .catch(error => {
                console.error('Error loading DOCX library', error);
            });
    }

    loadQuoteRecord() {
        loadOrderFormQuoteData({ quoteId: this.recordId })
            .then(result => {
                this.loadFileName(result);
                this.quoteRecord = result;
            })
            .catch(error => { console.error('Error loading quote', error); });
    }
    fileNameGenerated = '';
    loadFileName(result) {
        getOrderFormFileName({ quote: result })
            .then(result => {
                console.log(result + '----------result');
                this.fileNameGenerated = result;
            })
            .catch(error => { console.error('Error loading quote', error); });
    }

    // ---------------------------------------------------------------
    // Computed screen visibility
    // ---------------------------------------------------------------
    get showFormatSelection() { return this.currentScreen === 'formatSelection'; }
    get showPdfButtons() { return this.currentScreen === 'pdf'; }
    get showWordButtons() { return this.currentScreen === 'word'; }

    // ---------------------------------------------------------------
    // Card selection
    // ---------------------------------------------------------------
    get pdfCardClass() {
        return this.selectedFormat === 'pdf'
            ? 'format-card-container format-card-selected'
            : 'format-card-container';
    }
    get wordCardClass() {
        return this.selectedFormat === 'word'
            ? 'format-card-container format-card-selected'
            : 'format-card-container';
    }

    selectPdfFormat() { this.selectedFormat = 'pdf'; this.handleContinue(); }
    selectWordFormat() { this.selectedFormat = 'word'; this.handleContinue(); }

    handleContinue() {
        this.currentScreen = this.selectedFormat === 'pdf' ? 'pdf' : 'word';
    }
    handleBack() {
        this.currentScreen = 'formatSelection';
        this.selectedFormat = '';
    }

    // ---------------------------------------------------------------
    // PDF — attach + download  (mirrors handleAttachanddownload)
    // ---------------------------------------------------------------
    handleAttachanddownload() {
        this.isProcessing = true;
        this.processingMessage = 'Generating and attaching Order Form PDF to record...';
        this.showSuccess = false;

        generateAndAttachOrderFormPDF({ quoteId: this.recordId })
            .then(contentDocumentId => {
                const downloadUrl = `/sfc/servlet.shepherd/document/download/${contentDocumentId}`;
                const link = document.createElement('a');
                link.href = downloadUrl;
                link.download = `Partner_Order_Form_${this.recordId}.pdf`;
                link.target = '_blank';
                document.body.appendChild(link);
                link.click();
                document.body.removeChild(link);

                this.isProcessing = false;
                this.showSuccess = true;
                this.successMessage = '✓ Order Form PDF downloaded and attached to the record!';
                this.showToast('Success', 'Order Form PDF downloaded and attached to record', 'success');

                setTimeout(() => { this.refreshAndClose(); }, 2000);
            })
            .catch(error => {
                this.isProcessing = false;
                const msg = error.body?.message || 'An error occurred while generating the Order Form PDF';
                this.showToast('Error', msg, 'error');
            });
    }

    handleCancel() { this.closeAction(); }

    closeAction() { this.dispatchEvent(new CloseActionScreenEvent()); }
    refreshAndClose() { this.dispatchEvent(new CloseActionScreenEvent()); }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({
            title, message, variant,
            mode: variant === 'success' ? 'dismissable' : 'sticky'
        }));
    }
    showErrorToast(title, message) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant: 'error' }));
    }

    // ---------------------------------------------------------------
    // Word generation entry point
    // ---------------------------------------------------------------
    async generateWordBoth() {
        await this.generateWord('both');
    }

    // ---------------------------------------------------------------
    // Full Word document builder  (matches DocuSign template structure)
    // ---------------------------------------------------------------
    async generateWord(mode = 'both') {
        try {
            this.isLoading = true;

            // --- Load data ---
            const data = await getOrderFormData({ quoteId: this.recordId });
            // Load state & country mappings
            const [stateMappings, countryMappings] = await Promise.all([
                getStateMappings(),
                getCountryMappings()
            ]);

            // Helper: resolve abbreviation → full name (falls back to original)
            const resolveState = code => !code ? '' : (stateMappings[code.toUpperCase().trim()] || code);
            const resolveCountry = code => !code ? '' : (countryMappings[code.toUpperCase().trim()] || code);
            // --- Draft watermark image ---
            const isApproved = data.quote.ApprovalStatus__c === 'Approved';
            let draftWatermarkBase64 = '';
            if (!isApproved) {
                try {
                    const resp = await fetch('/resource/draftImageWordKis');
                    const blob = await resp.blob();
                    draftWatermarkBase64 = await new Promise(resolve => {
                        const r = new FileReader();
                        r.onloadend = () => resolve(r.result.split(',')[1]);
                        r.readAsDataURL(blob);
                    });
                } catch (e) {
                    console.warn('Could not load draft watermark', e);
                }
            }
            // --- Footer image ---
            const footerResponse = await fetch('/resource/Nile_OF_Footer');
            const footerBlob = await footerResponse.blob();
            const footerBase64 = await new Promise(resolve => {
                const r = new FileReader();
                r.onloadend = () => resolve(r.result.split(',')[1]);
                r.readAsDataURL(footerBlob);
            });

            // --- Nile logo ---
            const logoResponse = await fetch('/resource/Nile_Logo_New');
            const logoBlob = await logoResponse.blob();
            const logoBase64 = await new Promise(resolve => {
                const r = new FileReader();
                r.onloadend = () => resolve(r.result.split(',')[1]);
                r.readAsDataURL(logoBlob);
            });

            const {
                Document, Packer, Paragraph, Table, TableRow, TableCell,
                TextRun, Header, Footer, AlignmentType, WidthType, ImageRun,
                UnderlineType, BorderStyle, VerticalAlign
            } = window.docx;

            // ---- Reusable border presets ----
            const noBorders = {
                top: { style: 'none' },
                bottom: { style: 'none' },
                left: { style: 'none' },
                right: { style: 'none' },
                insideHorizontal: { style: 'none' },
                insideVertical: { style: 'none' }
            };

            const bordersAround = {
                top: { style: 'single', size: 6, color: '000000' },
                bottom: { style: 'single', size: 6, color: '000000' },
                left: { style: 'single', size: 6, color: '000000' },
                right: { style: 'single', size: 6, color: '000000' },
                insideHorizontal: { style: 'none' },
                insideVertical: { style: 'none' }
            };

            const lightBorders = {
                top: { style: 'single', size: 1, color: 'CCCCCC' },
                bottom: { style: 'single', size: 1, color: 'CCCCCC' },
                left: { style: 'single', size: 1, color: 'CCCCCC' },
                right: { style: 'single', size: 1, color: 'CCCCCC' },
                insideHorizontal: { style: 'single', size: 1, color: 'CCCCCC' },
                insideVertical: { style: 'single', size: 1, color: 'CCCCCC' }
            };

            // ---- Formatters ----

            const fmtDate = val => {
                if (!val) return '';

                const parts = val.split('-');
                if (parts.length !== 3) return val;

                const date = new Date(parts[0], parts[1] - 1, parts[2]);

                return new Intl.DateTimeFormat('en-US', {
                    month: 'short',
                    day: '2-digit',
                    year: 'numeric'
                }).format(date);
            };

            const fmtCurrency = val =>
                new Intl.NumberFormat('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(val ?? 0);
            const str = val => (val == null ? '' : String(val));

            // ---- Helper: simple label/value cell pair (no border) ----
            // const labelCell = (text, bold = false) => new TableCell({
            //     borders: noBorders,
            //     children: [new Paragraph({ children: [new TextRun({ text: str(text), bold })] })]
            // });
            const labelCell = (text, bold = false) => new TableCell({
                borders: noBorders,
                verticalAlign: window.docx.VerticalAlign.CENTER, // ✅ vertical center
                children: [
                    new Paragraph({
                        spacing: { before: 0, after: 0, line: 240 }, // ✅ tight line height
                        alignment: AlignmentType.LEFT,
                        children: [
                            new TextRun({
                                text: str(text),
                                bold,
                                size: 16 // consistent font size
                            })
                        ]
                    })
                ]
            });
            const labelCellCenter = (text, bold = false) => new TableCell({
                borders: noBorders,
                children: [new Paragraph({ alignment: AlignmentType.CENTER, children: [new TextRun({ text: str(text), bold })] })]
            });
            const borderedCell = (text, bold = false, align = AlignmentType.LEFT) => new TableCell({
                verticalAlign: VerticalAlign.CENTER,
                margins: { left: 80, right: 80 },
                children: [new Paragraph({
                    alignment: align, children: [new TextRun({
                        text: str(text), bold, size: 16,
                        font: 'Aptos'
                    })]
                })]
            });

            const headerCellSub = (text) => new TableCell({
                borders: {
                    left: { style: 'single', size: 6, color: '000000' }
                },
                margins: { left: 100 },
                children: [new Paragraph({
                    alignment: AlignmentType.LEFT, children: [new TextRun({
                        text: str(text), size: 16,
                        font: 'Aptos'
                    })]
                })]
            });
            const borderedCellSub = (text, bold = false, align = AlignmentType.LEFT) => new TableCell({
                borders: {
                    right: { style: 'single', size: 6, color: '000000' }
                },
                children: [new Paragraph({
                    alignment: align, children: [new TextRun({
                        text: str(text), bold, size: 16,
                        font: 'Aptos'
                    })]
                })]
            });

            const headerCell = (text, align = AlignmentType.CENTER) => new TableCell({
                verticalAlign: VerticalAlign.CENTER,
                margins: { left: 100 },
                shading: { fill: '#0E4EAF' },
                children: [new Paragraph({
                    alignment: align,
                    children: [new TextRun({
                        text: str(text),
                        bold: true,
                        size: 16,
                        font: 'Aptos',
                        color: '#FFFFFF'
                    })]
                })]
            });

            const sectionTitle = (text) => new Paragraph({
                children: [new TextRun({ text, bold: true, size: 22, font: 'Aptos' })],
                spacing: { before: 100, after: 100 }
            });

            // const sectionTitleTerms = (text) => new Paragraph({
            //     children: [new TextRun({ text, bold: true, size: 22, font: 'Aptos' })],
            //     spacing: { before: 300, after: 100 }
            // });
            const sectionTitleTerms = (text) => new Paragraph({
                pageBreakBefore: true,
                children: [new TextRun({ text, bold: true, size: 22, font: 'Aptos' })],
                spacing: { before: 300, after: 100 }
            });

            const defaultText = {
                size: 16,
                font: 'Aptos'
            };

            const children = [];

            // ==============================================
            // HEADER (logo + title + date)
            // ==============================================
            const headerChildren = [];

            if (!isApproved && draftWatermarkBase64) {
                headerChildren.push(new Paragraph({
                    children: [new ImageRun({
                        data: draftWatermarkBase64,
                        transformation: { width: 700, height: 1000 },
                        floating: {
                            horizontalPosition: { align: 'center' },
                            verticalPosition: { offset: 104400 },
                            behindDocument: true,
                            allowOverlap: true,
                            lockAnchor: false
                        }
                    })],
                    spacing: { before: 0, after: 0 }
                }));
            }

            headerChildren.push(new Table({
                width: { size: 100, type: WidthType.PERCENTAGE },
                layout: window.docx.TableLayoutType.FIXED,
                columnWidths: [2000, 4000, 2000], // keep symmetric
                borders: noBorders,
                rows: [new TableRow({
                    children: [
                        // LEFT: Logo
                        new TableCell({
                            borders: noBorders,
                            children: [new Paragraph({
                                children: [
                                    new ImageRun({
                                        data: logoBase64,
                                        transformation: { width: 97, height: 49 }
                                    })
                                ],
                                alignment: AlignmentType.LEFT
                            })]
                        }),

                        // CENTER: Title
                        new TableCell({
                            borders: noBorders,
                            children: [new Paragraph({
                                children: [
                                    new TextRun({
                                        text: 'Channel Partner Order Form',
                                        bold: true,
                                        color: '6A6FB5',
                                        size: 34
                                    })
                                ],
                                alignment: AlignmentType.CENTER
                            })]
                        }),

                        // RIGHT: Empty (IMPORTANT for centering)
                        new TableCell({
                            borders: noBorders,
                            children: [new Paragraph('')]
                        })
                    ]
                })]
            }));

            headerChildren.push(
                //new Paragraph({ border: { bottom: { style: 'single', size: 12, color: '000000' } } }),
                new Paragraph({})
            );

            const header = new Header({ children: headerChildren });

            // ==============================================
            // HEADER INFO TABLE  (Quote#, Sales Rep, etc.)
            // ==============================================
            const today = fmtDate(new Date().toISOString().split('T')[0]);
            const expirationDate = fmtDate(data.quote.SBQQ__ExpirationDate__c);

            children.push(new Table({
                indent: {
                    size: 2000,              // ✅ THIS works
                    type: WidthType.DXA
                },
                width: { size: 8200, type: WidthType.DXA },
                layout: window.docx.TableLayoutType.FIXED, // ✅ IMPORTANT
                columnWidths: [1800, 1700, 1500, 3200],
                borders: noBorders,
                rows: [
                    new TableRow({
                        height: { value: 200, rule: "atLeast" }, // ✅ fixed row height
                        children: [
                            labelCell('Quote number'),
                            labelCell(data.quote.Name),
                            labelCell('By Name'),
                            labelCell(data.quote.SBQQ__SalesRep__r?.Name)
                        ]
                    }),
                    new TableRow({
                        height: { value: 200, rule: "atLeast" },
                        children: [
                            labelCell('Order Form Date'),
                            labelCell(today),
                            labelCell('Email'),
                            new TableCell({
                                borders: noBorders,
                                verticalAlign: window.docx.VerticalAlign.CENTER,
                                children: [
                                    new Paragraph({
                                        spacing: { before: 0, after: 0, line: 240 },
                                        alignment: AlignmentType.LEFT,
                                        children: [
                                            new window.docx.ExternalHyperlink({
                                                link: `mailto:${str(data.quote.SBQQ__SalesRep__r?.Email)}`,
                                                children: [
                                                    new TextRun({
                                                        text: str(data.quote.SBQQ__SalesRep__r?.Email),
                                                        style: "Hyperlink",
                                                        size: 16
                                                    })
                                                ]
                                            })
                                        ]
                                    })
                                ]
                            })
                        ]
                    }),
                    new TableRow({
                        height: { value: 200, rule: "atLeast" },
                        children: [
                            labelCell('Valid Through'),
                            labelCell(expirationDate),
                            labelCell('Phone'),
                            labelCell(data.quote.SBQQ__SalesRep__r?.Phone)
                        ]
                    })
                ]
            }));

            // ==============================================
            // CONTACT INFORMATION
            // ==============================================
            const locationSet = new Set(
                (data.locationLines || []).map(l => l.locationLine?.Location__c)
            );

            const hasMultipleLocations = locationSet.size > 1;

            let firstLocationAddress = '';

            if (data.locationLines && data.locationLines.length > 0) {
                const first = data.locationLines[0];

                // const locStreet = first.Location__r?.Address__Street__s || '';
                // const locCity = first.Location__r?.Address__City__s || '';
                // const locState = resolveState(first.Location__r?.Address__StateCode__s || '');   // ✅
                // const locPostal = first.Location__r?.Address__PostalCode__s || '';
                // const locCountry = resolveCountry(first.Location__r?.Address__CountryCode__s || ''); // ✅
                const locStreet =
                    first.locationLine.Location__r?.Address__Street__s || '';

                const locCity =
                    first.locationLine.Location__r?.Address__City__s || '';

                const locState = resolveState(
                    first.locationLine.Location__r?.Address__StateCode__s || ''
                );

                const locPostal =
                    first.locationLine.Location__r?.Address__PostalCode__s || '';

                const locCountry = resolveCountry(
                    first.locationLine.Location__r?.Address__CountryCode__s || ''
                );

                let locCityStatePostal = '';
                if (locCity) locCityStatePostal += locCity;
                if (locState) locCityStatePostal += locCityStatePostal ? `, ${locState}` : locState;
                if (locPostal) locCityStatePostal += locCityStatePostal ? ` ${locPostal}` : locPostal;

                firstLocationAddress = [locStreet, locCityStatePostal, locCountry]
                    .filter(l => l && l.trim())
                    .join('\n');
            }

            const billingStreet = data.quote.SBQQ__BillingStreet__c || '';
            const billingCity = data.quote.SBQQ__BillingCity__c || '';
            const billingState = resolveState(data.quote.SBQQ__BillingState__c || '');
            const billingPostalCode = data.quote.SBQQ__BillingPostalCode__c || '';
            const billingCountry = resolveCountry(data.quote.SBQQ__BillingCountry__c || '');

            // ✅ Build City, State PostalCode
            let billingCityStatePostal = '';

            if (billingCity) {
                billingCityStatePostal += billingCity;
            }

            if (billingState) {
                billingCityStatePostal += billingCityStatePostal
                    ? `, ${billingState}`
                    : billingState;
            }

            if (billingPostalCode) {
                billingCityStatePostal += billingCityStatePostal
                    ? ` ${billingPostalCode}`
                    : billingPostalCode;
            }

            // ✅ Final address lines
            const billingAddressLines = [
                billingStreet,
                billingCityStatePostal,
                billingCountry
            ].filter(line => line && line.trim());

            children.push(new Paragraph({
                children: [
                    new TextRun({
                        text: 'Contact Information',
                        bold: true,
                        size: 22
                    })
                ],
                spacing: { before: 100, after: 100 }
            }));

            // Bill-to / Ship-to
            children.push(new Table({
                width: { size: 10500, type: WidthType.DXA },
                layout: window.docx.TableLayoutType.FIXED,
                columnWidths: [3250, 3250, 4000],
                borders: {
                    top: { style: 'single', size: 6, color: '000000' },
                    bottom: { style: 'single', size: 6, color: '000000' },
                    left: { style: 'single', size: 6, color: '000000' },
                    right: { style: 'single', size: 6, color: '000000' },
                    insideHorizontal: { style: 'none' },
                    insideVertical: { style: 'none' }
                },
                rows: [

                    // 🔹 Row 1 → Bill-to & Ship-to
                    new TableRow({
                        children: [
                            new TableCell({
                                columnSpan: 2,
                                margins: {
                                    left: 100 // ✅ padding
                                },
                                borders: {
                                    right: { style: 'single', size: 6, color: '000000' }
                                },
                                children: [
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: 'Bill-to:', bold: true, ...defaultText })
                                        ]
                                    }),

                                    // ✅ FIXED
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: str(data.quote.SBQQ__BillingName__c), ...defaultText })
                                        ]
                                    }),

                                    // ✅ FIXED
                                    new Paragraph({
                                        children: billingAddressLines.flatMap((line, index) => [
                                            new TextRun({
                                                text: str(line),
                                                ...defaultText
                                            }),

                                            ...(index < billingAddressLines.length - 1
                                                ? [new TextRun({ break: 1 })]
                                                : [])
                                        ])
                                    })
                                ]
                            }),
                            new TableCell({
                                margins: {
                                    left: 100 // ✅ padding
                                },
                                children: [
                                    new Paragraph({ children: [new TextRun({ text: 'Ship-to:', bold: true, ...defaultText })] }),
                                    // ✅ FIXED
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: str(data.quote.SBQQ__ShippingName__c), ...defaultText })
                                        ]
                                    }),
                                    new Paragraph({
                                        children: hasMultipleLocations
                                            ? [
                                                new TextRun({
                                                    text: 'Refer to the Location Details table below.',
                                                    ...defaultText
                                                })
                                            ]
                                            : firstLocationAddress
                                                .split('\n')
                                                .flatMap((line, index, arr) => [
                                                    new TextRun({
                                                        text: str(line),
                                                        ...defaultText
                                                    }),

                                                    ...(index < arr.length - 1
                                                        ? [new TextRun({ break: 1 })]
                                                        : [])
                                                ])
                                    })
                                    // new Paragraph({
                                    //     children: [
                                    //         new TextRun({
                                    //             text: hasMultipleLocations
                                    //                 ? 'Refer to the Location Details table below.'
                                    //                 : str(firstLocationAddress),
                                    //             ...defaultText
                                    //         })
                                    //     ]
                                    // })
                                ]
                            })
                        ]
                    }),

                    // 🔹 Row 2 → Blank
                    new TableRow({
                        margins: {
                            left: 100 // ✅ padding
                        },
                        children: [
                            new TableCell({
                                columnSpan: 2,
                                borders: {
                                    right: { style: 'single', size: 6, color: '000000' }
                                },
                                children: [
                                    new Paragraph('')
                                ]
                            }),
                            new TableCell({
                                children: [
                                    new Paragraph('')
                                ]
                            })
                        ]
                    }),

                    // 🔹 Row 3 → Billing Contact & End User Contact
                    new TableRow({
                        children: [
                            new TableCell({
                                margins: {
                                    left: 100 // ✅ padding
                                },
                                borders: {
                                    right: { style: 'none' } // ❌ remove divider
                                },
                                children: [
                                    new Paragraph({ children: [new TextRun({ text: 'Billing contact:', bold: true, ...defaultText })] }),
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: str(data.quote.Partner_Billing_Contact__r?.Name), ...defaultText })
                                        ]
                                    }),

                                    // new Paragraph({
                                    //     children: [
                                    //         new TextRun({ text: str(data.quote.Partner_Billing_Contact__r?.Email), ...defaultText })
                                    //     ]
                                    // }),
                                    new Paragraph({
                                        children: [
                                            new window.docx.ExternalHyperlink({
                                                link: `mailto:${str(data.quote.Partner_Billing_Contact__r?.Email)}`,
                                                children: [
                                                    new TextRun({
                                                        text: str(data.quote.Partner_Billing_Contact__r?.Email),
                                                        style: "Hyperlink",
                                                        ...defaultText
                                                    })
                                                ]
                                            })
                                        ]
                                    }),
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: str(data.quote.Partner_Billing_Contact__r?.Phone), ...defaultText })
                                        ]
                                    })
                                ]
                            }),
                            new TableCell({
                                margins: {
                                    left: 100 // ✅ padding
                                },
                                borders: {
                                    right: { style: 'single', size: 6, color: '000000' } // ✅ ADD THIS
                                },
                                children: [
                                    new Paragraph({ children: [new TextRun({ text: 'Main Contact: ', bold: true, ...defaultText })] }),
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: str(data.quote.Partner_Contact__r?.Name), ...defaultText })
                                        ]
                                    }),

                                    // new Paragraph({
                                    //     children: [
                                    //         new TextRun({ text: str(data.quote.Partner_Contact__r?.Email), ...defaultText })
                                    //     ]
                                    // }),
                                    new Paragraph({
                                        children: [
                                            new window.docx.ExternalHyperlink({
                                                link: `mailto:${str(data.quote.Partner_Contact__r?.Email)}`,
                                                children: [
                                                    new TextRun({
                                                        text: str(data.quote.Partner_Contact__r?.Email),
                                                        style: "Hyperlink",
                                                        ...defaultText
                                                    })
                                                ]
                                            })
                                        ]
                                    }),
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: str(data.quote.Partner_Contact__r?.Phone), ...defaultText })
                                        ]
                                    })
                                ]
                            }),
                            new TableCell({
                                margins: {
                                    left: 100 // ✅ padding
                                },
                                borders: {
                                    left: { style: 'none' } // ❌ remove divider
                                },
                                children: [
                                    new Paragraph({ children: [new TextRun({ text: 'End User Contact:', bold: true, ...defaultText })] }),
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: str(data.quote.Main_Contact__r?.Name), ...defaultText })
                                        ]
                                    }),

                                    // new Paragraph({
                                    //     children: [
                                    //         new TextRun({ text: str(data.quote.Main_Contact__r?.Email), ...defaultText })
                                    //     ]
                                    // }),
                                    new Paragraph({
                                        children: [
                                            new window.docx.ExternalHyperlink({
                                                link: `mailto:${str(data.quote.Main_Contact__r?.Email)}`,
                                                children: [
                                                    new TextRun({
                                                        text: str(data.quote.Main_Contact__r?.Email),
                                                        style: "Hyperlink",
                                                        ...defaultText
                                                    })
                                                ]
                                            })
                                        ]
                                    }),
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: str(data.quote.Main_Contact__r?.Phone), ...defaultText })
                                        ]
                                    })
                                ]

                            })
                        ]
                    })
                ]
            }));

            // ==============================================
            // SUBSCRIPTION TERMS
            // ==============================================
            children.push(sectionTitle('Subscription Terms'));

            children.push(new Table({
                width: { size: 10500, type: WidthType.DXA },
                columnWidths: [1625, 1625, 2025, 1225, 2000, 2000],
                layout: window.docx.TableLayoutType.FIXED,
                borders: {
                    top: { style: 'single', size: 6, color: '000000' },
                    bottom: { style: 'single', size: 6, color: '000000' },
                    left: { style: 'single', size: 6, color: '000000' },
                    right: { style: 'single', size: 6, color: '000000' },
                    insideHorizontal: { style: 'none' },
                    insideVertical: { style: 'none' }
                },
                rows: [

                    // 🔹 Row 1 (TOP BORDER)
                    new TableRow({
                        height: {
                            value: 200,          // 🔼 increase this number
                            rule: "atLeast"      // or "exact"
                        },
                        children: [

                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                margins: { left: 100 },
                                children: [new Paragraph({ children: [new TextRun({ text: 'Payment Method', ...defaultText })] })]
                            }),
                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                children: [new Paragraph({ children: [new TextRun({ text: data.quote.Payment_Methods__c, ...defaultText })] })]
                            }),

                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                margins: { left: 100 },
                                borders: { left: { style: 'single', size: 6, color: '000000' } },
                                children: [new Paragraph({ children: [new TextRun({ text: 'Currency', ...defaultText })] })]
                            }),
                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                children: [new Paragraph({ children: [new TextRun({ text: 'USD', ...defaultText })] })]
                            }),

                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                margins: { left: 100 },
                                borders: { left: { style: 'single', size: 6, color: '000000' } },
                                children: [new Paragraph({ children: [new TextRun({ text: 'Term Start-date', ...defaultText })] })]
                            }),
                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                //borders: { top: { style: 'single', size: 6, color: '000000' } },
                                children: [new Paragraph({ children: [new TextRun({ text: fmtDate(data.quote.SBQQ__StartDate__c), ...defaultText })] })]
                            })

                        ]
                    }),

                    // 🔹 Row 2 (NO BORDERS)
                    new TableRow({
                        height: {
                            value: 200,          // 🔼 increase this number
                            rule: "atLeast"      // or "exact"
                        },
                        children: [

                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                margins: { left: 100 },
                                children: [new Paragraph({ children: [new TextRun({ text: 'Payment Terms', ...defaultText })] })]
                            }),
                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                children: [new Paragraph({ children: [new TextRun({ text: str(data.quote.SBQQ__PaymentTerms__c) + ' Days', ...defaultText })] })]
                            }),

                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                margins: { left: 100 },
                                borders: { left: { style: 'single', size: 6, color: '000000' } },
                                children: [new Paragraph({ children: [new TextRun({ text: 'Billing Frequency', ...defaultText })] })]
                            }),
                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                children: [new Paragraph({ children: [new TextRun({ text: data.quote.SBQQ__BillingFrequency__c, ...defaultText })] })]
                            }),

                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                margins: { left: 100 },
                                borders: { left: { style: 'single', size: 6, color: '000000' } },
                                children: [new Paragraph({ children: [new TextRun({ text: 'Term End-date', ...defaultText })] })]
                            }),
                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                children: [new Paragraph({ children: [new TextRun({ text: fmtDate(data.quote.SBQQ__EndDate__c), ...defaultText })] })]
                            })

                        ]
                    }),

                    // 🔹 Row 3 (BOTTOM BORDER)
                    new TableRow({
                        height: {
                            value: 200,          // 🔼 increase this number
                            rule: "exact"      // or "exact"
                        },
                        children: [

                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                margins: { left: 100 },
                                children: [new Paragraph({ children: [new TextRun({ text: 'PO number', ...defaultText })] })]
                            }),
                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                children: [new Paragraph({ children: [new TextRun({ text: data.quote.PO_Number__c || ' ', ...defaultText })] })]
                            }),

                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                margins: { left: 100 },
                                borders: { left: { style: 'single', size: 6, color: '000000' } },
                                children: [new Paragraph({ children: [new TextRun({ text: 'Renewal Term (months)', ...defaultText })] })]
                            }),
                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                children: [new Paragraph({ children: [new TextRun({ text: str(data.quote.SBQQ__RenewalTerm__c), ...defaultText })] })]
                            }),

                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                margins: { left: 100 },
                                borders: { left: { style: 'single', size: 6, color: '000000' } },
                                children: [new Paragraph({ children: [new TextRun({ text: 'Term (months)', ...defaultText })] })]
                            }),
                            new TableCell({
                                verticalAlign: VerticalAlign.CENTER,
                                children: [new Paragraph({ children: [new TextRun({ text: str(data.quote.SBQQ__SubscriptionTerm__c), ...defaultText })] })]
                            })

                        ]
                    })

                ]
            }));

            // ==============================================
            // SUMMARY OF SERVICES
            // ==============================================
            children.push(sectionTitle('Summary of Services'));

            const serviceRows = [
                new TableRow({
                    height: {
                        value: 300,          // 🔼 increase this number
                        rule: "atLeast"      // or "exact"
                    },
                    children: [
                        headerCell('Description'), headerCell('Qty'), headerCell('Duration'),
                        headerCell('Start-date'), headerCell('End-date'),
                        headerCell('Recurrent'), headerCell('Total Fees')
                    ]
                })
            ];

            (data.lines || []).forEach(line => {
                serviceRows.push(new TableRow({
                    height: {
                        value: 250, // 🔥 controls row height
                        rule: "atLeast" // very important
                    },
                    children: [
                        borderedCell(line.Description__c),
                        borderedCell(line.Quantity__c, false, AlignmentType.CENTER),
                        //borderedCell(line.Duration__c, false, AlignmentType.CENTER),
                        borderedCell(
                            (line.Duration__c || '').replace(/[()]/g, ''),
                            false,
                            AlignmentType.CENTER
                        ),
                        borderedCell(
                            line.Duration__c === 'One-Time' ? '' : fmtDate(line.Start_Date__c),
                            false,
                            AlignmentType.CENTER
                        ),

                        borderedCell(
                            (() => {

                                if (line.Duration__c === 'One-Time') {
                                    return '';
                                }

                                if (line.Start_Date__c && line.Duration_New__c) {

                                    // ✅ Parse safely without UTC shift
                                    const [year, month, day] = line.Start_Date__c
                                        .split('-')
                                        .map(Number);

                                    const startDate = new Date(year, month - 1, day);

                                    // Clone
                                    const calculatedEndDate = new Date(startDate);

                                    // ✅ Add duration months
                                    calculatedEndDate.setMonth(
                                        calculatedEndDate.getMonth() + Number(line.Duration_New__c)
                                    );

                                    // ✅ Minus 1 day
                                    calculatedEndDate.setDate(
                                        calculatedEndDate.getDate() - 1
                                    );

                                    // ✅ Format safely WITHOUT toISOString()
                                    const yyyy = calculatedEndDate.getFullYear();
                                    const mm = String(calculatedEndDate.getMonth() + 1).padStart(2, '0');
                                    const dd = String(calculatedEndDate.getDate()).padStart(2, '0');

                                    return fmtDate(`${yyyy}-${mm}-${dd}`);
                                }

                                return fmtDate(line.End_Date__c);

                            })(),
                            false,
                            AlignmentType.CENTER
                        ),
                        borderedCell(fmtCurrency(line.Recurrence_New__c), false, AlignmentType.RIGHT),
                        borderedCell(fmtCurrency(line.Net_Fees_2_Decimal_Places__c), false, AlignmentType.RIGHT)
                    ]
                }));
            });

            children.push(new Table({
                width: { size: 10500, type: WidthType.DXA },
                layout: window.docx.TableLayoutType.FIXED,
                columnWidths: [3000, 1000, 1100, 1250, 1250, 1300, 1600],
                borders: bordersAround,
                rows: serviceRows
            }));

            // Totals block
            const totalRows = [
                ['Annual Recurring', fmtCurrency(data.quote.Total_ACV__c)],
                ['Total Recurring', fmtCurrency(data.quote.Total_Recurring__c)],
                ['Total One-time', fmtCurrency(data.quote.Total_One_Time__c)],
                ['Total Contract', fmtCurrency(data.quote.Total_Contract__c)],
                ['Estimated Standard Shipping and Handling', fmtCurrency(data.quote.Shipping_Cost__c)],
                ['Total Fees', fmtCurrency(data.quote.Total_Payments__c)],
                ['First Payment', fmtCurrency(data.quote.First_Payment__c)]
            ];

            const totalTableRows = totalRows.map(([label, val], index) => {
                const isFirstRow = index === 0; // Recurring row
                const isShippingRow = label === 'Estimated Standard Shipping and Handling';
                const nonBoldRows = [
                    'Estimated Standard Shipping and Handling',
                    'First Payment'
                ];

                const isNonBoldRow = nonBoldRows.includes(label);
                return new TableRow({
                    height: {
                        value: 216,
                        rule: "exact"
                    },
                    children: [
                        new TableCell({
                            margins: { left: 80, right: 80 },
                            borders: isFirstRow ? {
                                top: { style: "single", size: 6, color: "000000" }
                            } : undefined,
                            children: [
                                new Paragraph({
                                    alignment: AlignmentType.RIGHT,
                                    children: [
                                        new TextRun({ text: label, bold: !isNonBoldRow, ...defaultText })
                                    ]
                                })
                            ]
                        }),
                        new TableCell({
                            margins: { left: 80, right: 80 },
                            borders: isFirstRow ? {
                                top: { style: "single", size: 6, color: "000000" }
                            } : undefined,
                            children: [
                                new Paragraph({
                                    alignment: AlignmentType.RIGHT,
                                    children: [
                                        new TextRun({ text: val, bold: !isNonBoldRow, ...defaultText })
                                    ]
                                })
                            ]
                        })
                    ]
                });
            });

            children.push(new Table({
                width: { size: 10500, type: WidthType.DXA },
                layout: window.docx.TableLayoutType.FIXED,
                columnWidths: [8900, 1600],
                borders: bordersAround,
                rows: totalTableRows
            }));

            // ==============================================
            // LOCATION DETAILS (FINAL FIX - TRUE MERGE)
            // ==============================================

            // children.push(sectionTitle('Location Details'));

            // // 🔹 COMMON CELL (SAME STRUCTURE)
            // const commonCell = (text, align = AlignmentType.LEFT, merge = null, borders = null) => new TableCell({
            //     verticalMerge: merge ? merge.value : undefined,
            //     verticalAlign: VerticalAlign.TOP,
            //     margins: { left: 80 },
            //     borders: borders || undefined,
            //     children: [
            //         new Paragraph({
            //             alignment: align,
            //             spacing: { before: 0, after: 0, line: 240 },
            //             children: [
            //                 new TextRun({
            //                     text: str(text || ''),
            //                     size: 16,
            //                     font: 'Aptos'
            //                 })
            //             ]
            //         })
            //     ]
            // });

            // // 🔹 SORT DATA
            // const sortedLines = [...(data.locationLines || [])].sort((a, b) =>
            //     (a.locationLine.Location__c || '').localeCompare(b.locationLine.Location__c || '')
            // );

            // // 🔹 BUILD ROWS
            // const locationRows = [];

            // const topBorderStyle = {
            //     top: { style: "single", size: 6, color: "000000" }
            // };

            // // Header
            // locationRows.push(new TableRow({
            //     children: [
            //         headerCell('Ship-to Address', AlignmentType.LEFT),
            //         headerCell('Description', AlignmentType.LEFT),
            //         headerCell('Qty'),
            //         // headerCell('Sq Ft'),
            //         headerCell('Start-date'),
            //         headerCell('End-date')
            //     ]
            // }));

            // let prevLocation = null;
            // let groupAddress = '';

            // sortedLines.forEach((loc, index) => {
            //     const locationKey = loc.Location__c || '';
            //     const nextLoc = sortedLines[index + 1];
            //     const nextLocationKey = nextLoc ? (nextLoc.Location__c || '') : null;

            //     const isLast = locationKey !== nextLocationKey;

            //     const isFirst = locationKey !== prevLocation;
            //     console.log(isFirst + '===isFirst===');
            //     // ✅ Capture address ONLY when present
            //     if (loc.Location_Address__c) {
            //         groupAddress = loc.Location_Address__c;
            //     }

            //     const street = loc.Location__r?.Address__Street__s || '';
            //     const city = loc.Location__r?.Address__City__s || '';
            //     //const state = loc.Location__r?.Address__StateCode__s || '';
            //     const state = resolveState(loc.Location__r?.Address__StateCode__s || '');   // ✅
            //     const postalCode = loc.Location__r?.Address__PostalCode__s || '';
            //     //const country = loc.Location__r?.Address__CountryCode__s || '';
            //     const country = resolveCountry(loc.Location__r?.Address__CountryCode__s || ''); // ✅

            //     // ✅ Build City, State PostalCode line dynamically
            //     let cityStatePostal = '';

            //     if (city) {
            //         cityStatePostal += city;
            //     }

            //     if (state) {
            //         cityStatePostal += cityStatePostal ? `, ${state}` : state;
            //     }

            //     if (postalCode) {
            //         cityStatePostal += cityStatePostal
            //             ? ` ${postalCode}`
            //             : postalCode;
            //     }

            //     // ✅ Build address lines dynamically
            //     const addressLines = [
            //         street,
            //         cityStatePostal,
            //         country
            //     ].filter(line => line && line.trim());

            //     locationRows.push(new TableRow({
            //         children: [
            //             new TableCell({
            //                 verticalMerge: isFirst ? "restart" : "continue",   // ✅ merge logic
            //                 verticalAlign: VerticalAlign.TOP,
            //                 margins: { left: 100 },
            //                 borders: isFirst ? topBorderStyle : null,          // ✅ border logic

            //                 children: [
            //                     new Paragraph({
            //                         alignment: AlignmentType.LEFT,             // ✅ alignment here
            //                         spacing: { before: 0, after: 0, line: 240 },

            //                         children: isFirst
            //                             ? [
            //                                 new TextRun({
            //                                     text: str(loc.Name),
            //                                     size: 16,
            //                                     font: 'Aptos'
            //                                 }),

            //                                 ...(addressLines.length
            //                                     ? [new TextRun({ break: 1 })]
            //                                     : []),

            //                                 ...addressLines.flatMap((line, index) => [
            //                                     new TextRun({
            //                                         text: str(line),
            //                                         size: 16,
            //                                         font: 'Aptos'
            //                                     }),

            //                                     ...(index < addressLines.length - 1
            //                                         ? [new TextRun({ break: 1 })]
            //                                         : [])
            //                                 ])
            //                             ]
            //                             : []
            //                     })
            //                 ]
            //             }),

            //             commonCell(
            //                 loc.Description__c,
            //                 AlignmentType.LEFT,
            //                 null,
            //                 isFirst ? topBorderStyle : null
            //             ),

            //             commonCell(
            //                 loc.Quantity__c,
            //                 AlignmentType.CENTER,
            //                 null,
            //                 isFirst ? topBorderStyle : null
            //             ),

            //             // commonCell(
            //             //     this.formatNumber(loc.Sq_ft_per_Floor__c),
            //             //     AlignmentType.CENTER,
            //             //     null,
            //             //     isFirst ? topBorderStyle : null
            //             // ),

            //             commonCell(
            //                 fmtDate(loc.Start_Date__c),
            //                 AlignmentType.CENTER,
            //                 null,
            //                 isFirst ? topBorderStyle : null
            //             ),

            //             commonCell(
            //                 fmtDate(loc.End_Date__c),
            //                 AlignmentType.CENTER,
            //                 null,
            //                 isFirst ? topBorderStyle : null
            //             )
            //         ]
            //     }));

            //     if (isLast) {
            //         locationRows.push(
            //             new TableRow({
            //                 height: {
            //                     value: 120, // 🔥 controls row height
            //                     rule: "exact" // very important
            //                 },
            //                 children: [
            //                     new TableCell({
            //                         columnSpan: 5,
            //                         children: [new Paragraph('')],
            //                         borders: {
            //                             top: { style: "none" },
            //                             bottom: { style: "none" },
            //                             left: { style: "none" },
            //                             right: { style: "none" }
            //                         }
            //                     })
            //                 ]
            //             })
            //         );
            //     }

            //     prevLocation = locationKey;
            // });

            // // 🔹 RENDER TABLE
            // children.push(new Table({
            //     width: { size: 10500, type: WidthType.DXA },
            //     layout: window.docx.TableLayoutType.FIXED,
            //     columnWidths: [3200, 3700, 600, 1500, 1500],
            //     borders: bordersAround,
            //     rows: locationRows
            // }));

            children.push(sectionTitle('Location Details'));

            // 🔹 COMMON CELL (SAME STRUCTURE)
            const commonCell = (text, align = AlignmentType.LEFT, merge = null, borders = null) => new TableCell({
                verticalMerge: merge ? merge.value : undefined,
                verticalAlign: VerticalAlign.TOP,
                margins: { left: 80 },
                borders: borders || undefined,
                children: [
                    new Paragraph({
                        alignment: align,
                        spacing: { before: 0, after: 0, line: 240 },
                        children: [
                            new TextRun({
                                text: str(text || ''),
                                size: 16,
                                font: 'Aptos'
                            })
                        ]
                    })
                ]
            });

            // 🔹 SORT DATA
            const sortedLines = [...(data.locationLines || [])].sort((a, b) =>
                (a.locationLine.Location__c || '').localeCompare(b.locationLine.Location__c || '')
            );

            // 🔹 BUILD ROWS
            const locationRows = [];

            const topBorderStyle = {
                top: { style: "single", size: 6, color: "000000" }
            };

            // Header
            locationRows.push(new TableRow({
                children: [
                    headerCell('Ship-to Address', AlignmentType.LEFT),
                    headerCell('Description', AlignmentType.LEFT),
                    headerCell('Qty'),
                    // headerCell('Sq Ft'),
                    headerCell('Start-date'),
                    headerCell('End-date')
                ]
            }));

            let prevLocation = null;
            let groupAddress = '';

            sortedLines.forEach((loc, index) => {
                const locationKey = loc.locationLine.Location__c || '';
                const nextLoc = sortedLines[index + 1];
                const nextLocationKey = nextLoc ? (nextLoc.locationLine.Location__c || '') : null;

                const isLast = locationKey !== nextLocationKey;

                const isFirst = locationKey !== prevLocation;
                console.log(isFirst + '===isFirst===');
                // ✅ Capture address ONLY when present
                if (loc.locationLine.Location_Address__c) {
                    groupAddress = loc.locationLine.Location_Address__c;
                }

                const street = loc.locationLine.Location__r?.Address__Street__s || '';
                const city = loc.locationLine.Location__r?.Address__City__s || '';
                //const state = loc.locationLine.Location__r?.Address__StateCode__s || '';
                const state = resolveState(loc.locationLine.Location__r?.Address__StateCode__s || '');   // ✅
                const postalCode = loc.locationLine.Location__r?.Address__PostalCode__s || '';
                //const country = loc.locationLine.Location__r?.Address__CountryCode__s || '';
                const country = resolveCountry(loc.locationLine.Location__r?.Address__CountryCode__s || ''); // ✅

                // ✅ Build City, State PostalCode line dynamically
                let cityStatePostal = '';

                if (city) {
                    cityStatePostal += city;
                }

                if (state) {
                    cityStatePostal += cityStatePostal ? `, ${state}` : state;
                }

                if (postalCode) {
                    cityStatePostal += cityStatePostal
                        ? ` ${postalCode}`
                        : postalCode;
                }

                // ✅ Build address lines dynamically
                const addressLines = [
                    street,
                    cityStatePostal,
                    country
                ].filter(line => line && line.trim());

                locationRows.push(new TableRow({
                    children: [
                        new TableCell({
                            verticalMerge: isFirst ? "restart" : "continue",   // ✅ merge logic
                            verticalAlign: VerticalAlign.TOP,
                            margins: { left: 100 },
                            borders: isFirst ? topBorderStyle : null,          // ✅ border logic

                            children: [
                                new Paragraph({
                                    alignment: AlignmentType.LEFT,             // ✅ alignment here
                                    spacing: { before: 0, after: 0, line: 240 },

                                    children: isFirst
                                        ? [
                                            new TextRun({
                                                text: str(loc.locationLine.Name),
                                                size: 16,
                                                font: 'Aptos'
                                            }),

                                            ...(addressLines.length
                                                ? [new TextRun({ break: 1 })]
                                                : []),

                                            ...addressLines.flatMap((line, index) => [
                                                new TextRun({
                                                    text: str(line),
                                                    size: 16,
                                                    font: 'Aptos'
                                                }),

                                                ...(index < addressLines.length - 1
                                                    ? [new TextRun({ break: 1 })]
                                                    : [])
                                            ])
                                        ]
                                        : []
                                }),
                                ...(isFirst && !data.quote.Override_Pricing_Calculator__c
    ? [
        new Table({
            width: { size: 5700, type: WidthType.DXA },
            layout: window.docx.TableLayoutType.FIXED,
            columnWidths: [2300, 3400],
            borders: noBorders,

            rows: [
                ['Building type', str(loc.locationLine.Location__r?.Building_Type__c)],
                [
                    'Sq Ft per Floor',
                    loc.locationLine.Location__r?.Sq_ft_per_Floor__c != null
                        ? new Intl.NumberFormat('en-US').format(
                            loc.locationLine.Location__r.Sq_ft_per_Floor__c
                        )
                        : ''
                ],
                ['Number of Floors', str(loc.locationLine.Location__r?.Number_of_Floors__c)],
                ['Closets per Floor', str(loc.locationLine.Location__r?.Number_of_Closets_per_floor__c)],
                ['Wired ports per floor', str(loc.locationLine.Location__r?.Wired_ports_per_floor__c)]
            ].map(([label, value], i) =>
                new TableRow({
                    children: [

                        // LABEL
                        new TableCell({
                            borders: noBorders,
                            children: [
                                new Paragraph({
                                    spacing: {
                                        before: i === 0 ? 240 : 0,
                                        after: 0,
                                        line: 240
                                    },
                                    children: [
                                        new TextRun({
                                            text: label,
                                            size: 16,
                                            font: 'Aptos',
                                        })
                                    ]
                                })
                            ]
                        }),

                        // VALUE
                        new TableCell({
                            borders: noBorders,
                            children: [
                                new Paragraph({
                                    spacing: {
                                        before: i === 0 ? 240 : 0,
                                        after: 0,
                                        line: 240
                                    },
                                    children: [
                                        new TextRun({
                                            text: value,
                                            size: 16,
                                            font: 'Aptos',
                                        })
                                    ]
                                })
                            ]
                        })

                    ]
                })
            )
        })
    ]
    : [])
                            ]
                        }),

                        // commonCell(
                        //     loc.Description__c,
                        //     AlignmentType.LEFT,
                        //     null,
                        //     isFirst ? topBorderStyle : null
                        // ),

                        new TableCell({
                            verticalAlign: VerticalAlign.TOP,
                            margins: { left: 80 },
                            borders: isFirst ? topBorderStyle : null,

                            children: [

                                new Paragraph({
                                    alignment: AlignmentType.LEFT,
                                    spacing: { before: 0, after: 0, line: 240 },

                                    children: [
                                        new TextRun({
                                            text: str(loc.locationLine.Description__c || ''),
                                            size: 16,
                                            font: 'Aptos'
                                        })
                                    ]
                                }),

                                ...(loc.customBomLines &&
                                    loc.customBomLines.length > 0 && loc.isLastInGroup && data.quote.Override_Pricing_Calculator__c
                                    ? [

                                        new Paragraph({
                                            spacing: { before: 80, after: 40 },

                                            children: [
                                                new TextRun({
                                                    text: 'Custom-BOM',
                                                    italics: true,
                                                    bold: true,
                                                    size: 16,
                                                    font: 'Aptos'
                                                })
                                            ]
                                        }),

                                        ...loc.customBomLines.map(bom => {

                                            const [label, qty] = bom.split('|');

                                            return new Paragraph({

                                                spacing: { before: 0, after: 0 },

                                                children: [
                                                    new TextRun({
                                                        text: `• ${label}`,
                                                        size: 16,
                                                        font: 'Aptos'
                                                    })
                                                ]
                                            });
                                        })
                                    ]
                                    : [])
                            ]
                        }),

                        new TableCell({

                            verticalAlign: VerticalAlign.TOP,
                            borders: isFirst ? topBorderStyle : null,

                            children: [

                                // Main Qty
                                new Paragraph({

                                    alignment: AlignmentType.CENTER,

                                    children: [
                                        new TextRun({
                                            text: String(
                                                parseInt(
                                                    loc.locationLine.Quantity__c,
                                                    10
                                                )
                                            ),
                                            size: 16,
                                            font: 'Aptos'
                                        })
                                    ]
                                }),

                                // Empty line before BOM qtys
                                ...(loc.customBomLines &&
                                    loc.customBomLines.length > 0 && loc.isLastInGroup && data.quote.Override_Pricing_Calculator__c
                                    ? [

                                        new Paragraph({
                                            children: [
                                                new TextRun({
                                                    text: '',
                                                    size: 16
                                                })
                                            ]
                                        }),

                                        // BOM qty rows
                                        ...loc.customBomLines.map(bom => {

                                            const [label, qty] = bom.split('|');

                                            return new Paragraph({

                                                alignment: AlignmentType.CENTER,
                                                spacing: { before: 0, after: 0 },

                                                children: [
                                                    new TextRun({
                                                        text: qty,
                                                        size: 16,
                                                        font: 'Aptos'
                                                    })
                                                ]
                                            });
                                        })
                                    ]
                                    : [])
                            ]
                        }),

                        // commonCell(
                        //     this.formatNumber(loc.locationLine.Sq_ft_per_Floor__c),
                        //     AlignmentType.CENTER,
                        //     null,
                        //     isFirst ? topBorderStyle : null
                        // ),

                        commonCell(
                            fmtDate(loc.locationLine.Start_Date__c),
                            AlignmentType.CENTER,
                            null,
                            isFirst ? topBorderStyle : null
                        ),

                        commonCell(
                            fmtDate(loc.locationLine.End_Date__c),
                            AlignmentType.CENTER,
                            null,
                            isFirst ? topBorderStyle : null
                        )
                    ]
                }));

                if (isLast) {
                    locationRows.push(
                        new TableRow({
                            height: {
                                value: 120, // 🔥 controls row height
                                rule: "exact" // very important
                            },
                            children: [
                                new TableCell({
                                    columnSpan: 5,
                                    children: [new Paragraph('')],
                                    borders: {
                                        top: { style: "none" },
                                        bottom: { style: "none" },
                                        left: { style: "none" },
                                        right: { style: "none" }
                                    }
                                })
                            ]
                        })
                    );
                }

                prevLocation = locationKey;
            });

            // 🔹 RENDER TABLE
            children.push(new Table({
                width: { size: 10500, type: WidthType.DXA },
                layout: window.docx.TableLayoutType.FIXED,
                columnWidths: [3200, 3700, 600, 1500, 1500],
                borders: bordersAround,
                rows: locationRows
            }));

            // ==============================================
            // TERMS & CONDITIONS
            // ==============================================
            children.push(sectionTitleTerms('Terms & Conditions'));

            const hasSDAP = data.hasSDAPProduct;

            const tcBullets = [
                hasSDAP
                    ? 'The “Nile Service Design and Activation Plus” services purchased under this Order Form are expressly limited to the design, coordination, installation, and activation of Nile-provided networking equipment required to deliver the subscribed Nile Access Services. All other services are excluded, including but not limited to base-building infrastructure, inter-floor cabling, power, rack build-out, construction activities, and any installation, integration, or migration of non-Nile equipment or systems. Cabling services, where applicable, are limited to labor only and assume standard cabling pathways and conditions. Cabling materials, union labor, complex or non-standard routing (including constrained pathways, special permitting, after-hours work, or non-standard installation environments) are expressly excluded.'
                    : 'Order does not include any implementation service such as Physical site survey for wired and wireless, any cabling services for ethernet or fiber connections, installation and rack and stack of Nile equipment, service activation, Integration and Migration Services that are non-Nile responsibilities.',
                'The Services fees do not include customs, any applicable logistics costs, or any applicable taxes. Expedited shipping is available at an additional cost.',
                "The proposed Nile Access Service in this Order Form is based on Nile\u2019s best understanding and estimate of the customer\u2019s environment and requirements for coverage, capacity, and performance at each building. If the final implementation of the Nile Access Service differs from the initial design due to changes in the customer\u2019s environment, requirements, or uncovered specific design elements necessary for the customer site, the revised Nile Access Service will be incorporated into this Order Form.",
                'PAYMENT TERMS. Channel Partner will be invoiced in advance in accordance with the Billing Frequency and Payment Terms set forth above for the amount(s) outlined above (\u201cFees\u201d). Fees shown above do not include any Taxes that may apply. Any such Taxes are the responsibility of the Channel Partner. Except as otherwise expressly stated in the Agreement, all Fees paid to Nile are hereunder nonrefundable and all subscriptions purchased herein are non-cancellable.',
                'SUBSCRIPTION TERMS. This Order Form is entered into as of the date last signed below (the \u201cEffective Date\u201d) between Nile, Inc. with offices at 3590 N First St, Suite 300, San Jose, CA 95134, USA (\u2018Nile\u2019), and the Channel Partner listed above (\u201cChannel Partner\u201d). This Channel Partner Order Form incorporates and is subject to the terms set forth in the Nile Channel Partner Agreement. To the extent that the terms of the Agreement conflict with the terms and conditions of this Channel Partner Order Form, the terms and conditions of this Channel Partner Order Form shall control.'
            ];

            tcBullets.forEach(bullet => {
                children.push(new Paragraph({
                    children: [
                        new TextRun({
                            text: bullet,
                            size: 16,   // ✅ 8pt
                            font: 'Aptos'
                        })
                    ],
                    numbering: {
                        reference: "tc-numbering",
                        level: 0
                    },
                    spacing: {
                        before: 120,
                        after: 120,
                        line: 300,
                        lineRule: "auto"
                    }
                }));
            });

            // Last bullet with hyperlink
            children.push(new Paragraph({
                children: [
                    new TextRun({
                        text: 'Channel Partner will include a link to the Nile Master Service Agreement i.e. ',
                        size: 16
                    }),
                    new TextRun({
                        text: 'https://nilesecure.com/termsandconditions',
                        underline: {},
                        color: 'E6007E',
                        size: 16
                    }),
                    new TextRun({
                        text: ' in Channel Partner\u2019s proposal to the End-user.',
                        size: 16
                    })
                ],
                numbering: {
                    reference: "tc-numbering",
                    level: 0
                },
                spacing: {
                    before: 120,
                    after: 120,
                    line: 300,
                    lineRule: "auto"
                }
            }));

            children.push(new Paragraph({
                children: [
                    new TextRun({
                        text: "The parties\u2019 authorized signatories have duly executed this Order Form as the Order Form Effective Date:",
                        size: 16 // ✅ 8pt
                    })
                ],
                spacing: { before: 200, after: 100 }
            }));

            // ==============================================
            // SIGNATURE BLOCK
            // ==============================================
            const sigLineCell = () => new TableCell({
                borders: { top: { style: 'none' }, left: { style: 'none' }, right: { style: 'none' }, bottom: { style: 'single', size: 6, color: '333333' } },
                children: [new Paragraph({ children: [new TextRun({ text: '' })] })]
            });
            const sigLabelCell = (label) => new TableCell({
                borders: noBorders,
                width: { size: 800, type: WidthType.DXA },
                children: [new Paragraph({
                    children: [new TextRun({
                        text: label,
                        size: 16,
                        font: 'Aptos'
                    })]
                })]
            });
            const sigValueCell = (value, underline = false) => new TableCell({
                borders: underline
                    ? { top: { style: 'none' }, left: { style: 'none' }, right: { style: 'none' }, bottom: { style: 'single', size: 6, color: '333333' }, insideHorizontal: { style: 'none' }, insideVertical: { style: 'none' } }
                    : noBorders,
                children: [new Paragraph({
                    children: [new TextRun({
                        text: str(value), size: 16,
                        font: 'Aptos'
                    })]
                })]
            });

            const buildSigBlock = (name, title, isBlank, date) => [
                new TableRow({ children: [sigLabelCell('By'), sigValueCell('', false)] }),
                new TableRow({ children: [sigLabelCell('Name'), sigValueCell(isBlank ? '' : name, false)] }),
                new TableRow({ children: [sigLabelCell('Title'), sigValueCell(isBlank ? '' : title, false)] }),
                new TableRow({ children: [sigLabelCell('Date'), sigValueCell(date, false)] })
            ];

            const nileTable = new Table({
                width: { size: 4500, type: WidthType.DXA },
                borders: noBorders,
                rows: buildSigBlock('Frank Wiacek', 'CRO', false, '')
            });

            const partnerTable = new Table({
                width: { size: 4500, type: WidthType.DXA },
                borders: noBorders,
                rows: buildSigBlock(data.quote.Partner_Signatory__r?.Name, data.quote.Partner_Signatory__r?.Title, false, '')
            });

            children.push(new Table({
                width: { size: 10000, type: WidthType.DXA },
                columnWidths: [5000, 5000],
                borders: noBorders,
                rows: [
                    new TableRow({
                        height: { value: 400, rule: "atLeast" },
                        children: [
                            new TableCell({
                                margins: {
                                    left: 300 // adjust value as needed
                                },
                                verticalAlign: VerticalAlign.CENTER,
                                //borders: lightBorders, 
                                children: [new Paragraph({
                                    children: [new TextRun({
                                        text: 'Nile Global, Inc.', bold: true, size: 16,
                                        font: 'Aptos'
                                    })]
                                })]
                            }),
                            new TableCell({
                                margins: {
                                    left: 600 // adjust value as needed
                                },
                                verticalAlign: VerticalAlign.CENTER,
                                //borders: lightBorders, 
                                children: [new Paragraph({
                                    children: [new TextRun({
                                        text: str(data.quote.Partner_Name_Formula__c), bold: true, size: 16,
                                        font: 'Aptos'
                                    })]
                                })]
                            })
                        ]
                    }),
                    new TableRow({
                        children: [
                            new TableCell({
                                margins: {
                                    left: 300 // adjust value as needed
                                },
                                //borders: lightBorders, 
                                children: [nileTable]
                            }),
                            new TableCell({
                                margins: {
                                    left: 600 // adjust value as needed
                                },
                                //borders: lightBorders, 
                                children: [partnerTable]
                            })
                        ]
                    })
                ]
            }));

            const footer = new Footer({
                children: [

                    // ✅ Address line
                    new Paragraph({
                        alignment: AlignmentType.CENTER,
                        children: [
                            new TextRun({
                                text: '3590 N First St, Suite 300, San Jose, CA 95134, United States America',
                                size: 16,
                                color: '666666',
                                font: 'Aptos'
                            })
                        ]
                    }),

                    // ✅ Website line
                    new Paragraph({
                        alignment: AlignmentType.CENTER,
                        children: [
                            new TextRun({
                                text: 'www.nilesecure.com',
                                size: 16,
                                color: '0563C1', // Word-like hyperlink color
                                underline: {}
                            })
                        ]
                    }),

                    // ✅ Page number (RIGHT SIDE)
                    new Paragraph({
                        alignment: AlignmentType.RIGHT,
                        children: [
                            new TextRun({
                                children: [window.docx.PageNumber.CURRENT], // ✅ this is page number
                                size: 16,
                                font: 'Aptos'
                            })
                        ]
                    }),

                    // ✅ Footer image (gradient bar)
                    new Paragraph({
                        children: [
                            new ImageRun({
                                data: footerBase64,
                                transformation: {
                                    width: 800,
                                    height: 13
                                },
                                floating: {
                                    horizontalPosition: {
                                        relative: "page",
                                        offset: 0
                                    },
                                    verticalPosition: {
                                        relative: "page",
                                        align: "bottom"
                                    },
                                    wrap: { type: "none" },
                                    behindDocument: false
                                }
                            })
                        ]
                    })
                ]
            });

            // ==============================================
            // DOCUMENT
            // ==============================================
            const doc = new Document({
                styles: {
                    default: {
                        document: {
                            run: { font: 'Aptos', size: 20 }
                        }
                    }
                },

                // ✅ ADD THIS BLOCK
                numbering: {
                    config: [
                        {
                            reference: "tc-numbering",
                            levels: [
                                {
                                    level: 0,
                                    format: "decimal",
                                    text: "%1.",
                                    suffix: "space",
                                    alignment: AlignmentType.LEFT,
                                    style: {
                                        // ✅ NUMBER FONT STYLE
                                        run: {
                                            size: 16,        // 8pt
                                            font: "Aptos"
                                        },
                                        paragraph: {
                                            indent: { left: 0, hanging: 0 }
                                        }
                                    }
                                }
                            ]
                        }
                    ]
                },

                sections: [{
                    headers: { default: header },
                    footers: { default: footer },
                    properties: {
                        page: {
                            size: {
                                width: 12240,
                                height: 15840
                            },
                            margin: {
                                top: 1296,      // 0.9"
                                bottom: 1152,   // 0.8"
                                left: 864,      // 0.6"
                                right: 864,     // 0.6"

                                header: 432,
                                footer: 432
                            }
                        }
                    },
                    children
                }]
            });

            // ==============================================
            // PACK + SAVE/DOWNLOAD
            // ==============================================
            const base64 = await Packer.toBase64String(doc);
            const today2 = new Date().toISOString().split('T')[0];
            const isDraft = !isApproved ? 'Draft_' : '';
            const fileName = this.fileNameGenerated;

            if (mode === 'download' || mode === 'both') {
                const link = document.createElement('a');
                link.href = 'data:application/vnd.openxmlformats-officedocument.wordprocessingml.document;base64,' + base64;
                link.download = fileName + '.docx';
                link.click();
            }

            // if (mode === 'attach' || mode === 'both') {
            //     await saveOrderFormWordFile({
            //         quoteId: this.recordId,
            //         fileName,
            //         base64Data: base64
            //     });
            // }

            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: 'Order Form Word document generated successfully.',
                variant: 'success'
            }));

            this.dispatchEvent(new CloseActionScreenEvent());

        } catch (e) {
            console.error(e);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Failed to generate Order Form Word document',
                variant: 'error'
            }));
        } finally {
            this.isLoading = false;
        }
    }

    formatNumber(value) {
        if (value === null || value === undefined) {
            return '';
        }
        return new Intl.NumberFormat('en-US').format(value);
    }
}