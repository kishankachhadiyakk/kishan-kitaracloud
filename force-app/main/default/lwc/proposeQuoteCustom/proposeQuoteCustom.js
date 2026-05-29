import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import generateAndAttachPDF from '@salesforce/apex/NileProposalService.generateAndAttachPDF';
import generatePDFForDownload from '@salesforce/apex/NileProposalService.generatePDFForDownload';
import getProposalData from '@salesforce/apex/NileProposalService.getProposalData';
import saveWordFile from '@salesforce/apex/NileProposalService.saveWordFile';
import loadQuoteData from '@salesforce/apex/NileProposalService.loadQuoteData';

import { getRecord } from 'lightning/uiRecordApi';
import USER_ID from '@salesforce/user/Id';
import PROFILE_NAME_FIELD from '@salesforce/schema/User.Profile.Name';
import getAllowedProfiles from '@salesforce/apex/NileProposalService.getAllowedProfiles';

//import DRAFT_IMAGE from '@salesforce/resourceUrl/draftImage';
import { loadScript } from 'lightning/platformResourceLoader';
//import docxImport from "@salesforce/resourceUrl/docxjs";
import DOCX from "@salesforce/resourceUrl/docx";



export default class ProposeQuoteCustom extends LightningElement {
    @api recordId;
    isProcessing = false;
    selectedFormat = '';
    currentScreen = 'loading'; // loading, formatSelection, pdf, word
    processingMessage = '';
    successMessage = '';
    showSuccess = false;
    docxLoaded = false;
    isLoading = false;
    quoteRecord;

    isWordAllowed = false;
    currentUserProfile = '';
    // Format options for radio group
    formatOptions = [
        { label: 'PDF', value: 'pdf' },
        { label: 'Word', value: 'word' }
    ];

    // Get current user's profile
    @wire(getRecord, { recordId: USER_ID, fields: [PROFILE_NAME_FIELD] })
    userDetails({ error, data }) {
        if (data) {
            this.currentUserProfile = data.fields.Profile.value.fields.Name.value;
            this.checkProfileAccess();
        } else if (error) {
            this.showErrorToast('Error loading user profile', error.body?.message);
            this.currentScreen = 'pdf'; // Default to PDF on error
        }
    }

    // Check if user's profile has access to Word format
    checkProfileAccess() {
        getAllowedProfiles()
            .then(result => {
                // result is a comma-separated string of allowed profiles
                if (result) {
                    const allowedProfiles = result.split(',').map(p => p.trim());
                    this.isWordAllowed = allowedProfiles.includes(this.currentUserProfile);
                }

                // Set initial screen based on access
                if (this.isWordAllowed) {
                    this.currentScreen = 'formatSelection';
                } else {
                    this.currentScreen = 'pdf';
                }
            })
            .catch(error => {
                this.showErrorToast('Error checking profile access', error.body?.message);
                this.currentScreen = 'pdf'; // Default to PDF on error
            });
    }

    showErrorToast(title, message) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title,
                message: message,
                variant: 'error'
            })
        );
    }

    // Computed properties for screen visibility
    get showFormatSelection() {
        return this.currentScreen === 'formatSelection';
    }

    get showPdfButtons() {
        return this.currentScreen === 'pdf';
    }

    get showWordButtons() {
        return this.currentScreen === 'word';
    }

    get showBackButton() {
        return this.isWordAllowed && (this.currentScreen === 'pdf' || this.currentScreen === 'word');
    }

    get continueDisabled() {
        return !this.selectedFormat;
    }

    // Handle format selection change
    // handleFormatChange(event) {
    //     this.selectedFormat = event.detail.value;
    // }

    // Computed classes for card selection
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

    // Handle card selection
    selectPdfFormat() {
        this.selectedFormat = 'pdf';
        this.handleContinue();
    }

    selectWordFormat() {
        this.selectedFormat = 'word';
        this.handleContinue();
    }

    // Handle continue button click
    handleContinue() {
        if (this.selectedFormat === 'pdf') {
            this.currentScreen = 'pdf';
        } else if (this.selectedFormat === 'word') {
            this.currentScreen = 'word';
        }
    }

    // Handle back button
    handleBack() {
        this.currentScreen = 'formatSelection';
        this.selectedFormat = '';
    }

    async connectedCallback() {

        await loadScript(this, DOCX)
            .then(() => {
                this.docxLoaded = true;

                console.log('success DOCX lib');
                console.log(window.docx);
                //this.xlsxJs = window.JSPDF;
                this.getQuoteRecord();

            })
            .catch(error => {
                console.log(error);
                console.error('Error loading DOCX library', error);
            });
    }

    getQuoteRecord() {
        loadQuoteData({ quoteId: this.recordId })
            .then(result => {
                this.quoteRecord = result;
            })
            .catch(error => {

            });
    }

    handleDownload() {
        this.isProcessing = true;
        this.processingMessage = 'Generating PDF for download...';
        this.showSuccess = false;

        generatePDFForDownload({ quoteId: this.recordId })
            .then(contentDocumentId => {
                // Construct download URL
                const downloadUrl = `/sfc/servlet.shepherd/document/download/${contentDocumentId}`;
                //let filename = this.quoteRecord.SBQQ__Opportunity2__r.Partner_Account__c == null ? 'Customer_Proposal': 'Partner_Proposal' + this.quoteRecord.Name ;
                //alert(filename);
                // Create a temporary link and trigger download
                const link = document.createElement('a');
                link.href = downloadUrl;
                link.download = `Partner_Proposal_${this.recordId}.pdf`;
                document.body.appendChild(link);
                link.click();
                document.body.removeChild(link);

                this.isProcessing = false;
                this.showToast('Success', 'PDF download initiated', 'success');

                // Close modal after brief delay
                setTimeout(() => {
                    this.closeAction();
                }, 1500);
            })
            .catch(error => {
                this.isProcessing = false;
                const errorMessage = error.body?.message || 'An error occurred while generating the PDF';
                this.showToast('Error', errorMessage, 'error');
            });
    }

    handleAttach() {
        this.isProcessing = true;
        this.processingMessage = 'Generating PDF and attaching to record...';
        this.showSuccess = false;

        generateAndAttachPDF({ quoteId: this.recordId })
            .then(result => {
                this.isProcessing = false;
                this.showSuccess = true;
                this.successMessage = '✓ PDF successfully attached to the record!';

                this.showToast('Success', 'Partner Proposal attached to record', 'success');

                // Close modal and refresh after showing success
                setTimeout(() => {
                    this.refreshAndClose();
                }, 1000);
            })
            .catch(error => {
                this.isProcessing = false;
                const errorMessage = error.body?.message || 'An error occurred while generating the PDF';
                this.showToast('Error', errorMessage, 'error');
            });
    }

    handleCancel() {
        this.closeAction();
    }

    closeAction() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    refreshAndClose() {
        // Refresh the page to show the new file
        this.dispatchEvent(new CloseActionScreenEvent());
        // Use setTimeout to ensure modal closes before refresh
        setTimeout(() => {
            //location.reload();
        }, 300);
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title,
                message: message,
                variant: variant,
                mode: variant === 'success' ? 'dismissable' : 'sticky'
            })
        );
    }

    handleAttachanddownload() {
        this.isProcessing = true;
        this.processingMessage = 'Generating and attaching PDF to record...';
        this.showSuccess = false;

        // First, generate and attach the PDF
        generateAndAttachPDF({ quoteId: this.recordId })
            .then(contentDocumentId => {
                this.processingMessage = 'PDF attached! Preparing download...';

                // Construct download URL for the attached file
                const downloadUrl = `/sfc/servlet.shepherd/document/download/${contentDocumentId}`;

                // Create a temporary link and trigger download
                const link = document.createElement('a');
                link.href = downloadUrl;
                link.download = `Partner_Proposal_${this.recordId}.pdf`;
                link.target = '_blank';
                document.body.appendChild(link);
                link.click();
                document.body.removeChild(link);

                // Show success
                this.isProcessing = false;
                this.showSuccess = true;
                this.successMessage = '✓ PDF downloaded and attached to the record!';

                this.showToast('Success', 'PDF downloaded and attached to record', 'success');

                // Close modal and refresh
                setTimeout(() => {
                    this.refreshAndClose();
                }, 2000);
            })
            .catch(error => {
                this.isProcessing = false;
                const errorMessage = error.body?.message || 'An error occurred while generating the PDF';
                this.showToast('Error', errorMessage, 'error');
            });
    }

    //word using library
    async downloadWord() {
        await this.generateWord('download');
    }

    async attachWord() {
        await this.generateWord('attach');
    }

    async generateWordBoth() {
        await this.generateWord('both');
    }


    async generateWord(mode = 'both') {
        try {
            this.isLoading = true;
            //const draftImageBase64 = await this.loadImageAsBase64(DRAFT_IMAGE);

            const draftWatermarkResponse = await fetch('/resource/draftImageWordKis'); // Replace with your actual static resource name


            // -------------------------------
            // Load data
            // -------------------------------
            const data = await getProposalData({ quoteId: this.recordId });
            let draftWatermarkBase64 = "";
            const isApproved = data.quote.ApprovalStatus__c === 'Approved';
            if (!isApproved) {
                const draftWatermarkBlob = await draftWatermarkResponse.blob();
                draftWatermarkBase64 = await new Promise((resolve) => {
                    const reader = new FileReader();
                    reader.onloadend = () => resolve(reader.result.split(',')[1]);
                    reader.readAsDataURL(draftWatermarkBlob);
                });
            }
            // const {
            //     Document,
            //     Packer,
            //     Paragraph,
            //     Table,
            //     TableRow,
            //     TableCell,
            //     TextRun,
            //     Header,
            //     AlignmentType,
            //     WidthType,
            //     ImageRun
            // } = window.docx;
            const {
                Document, Packer, Paragraph, Table, TableRow, TableCell,
                TextRun, Header, Footer, AlignmentType, WidthType, ImageRun,
                UnderlineType, BorderStyle, VerticalAlign
            } = window.docx;

            // --- Footer image ---
            const footerResponse = await fetch('/resource/Nile_OF_Footer');
            const footerBlob = await footerResponse.blob();
            const footerBase64 = await new Promise(resolve => {
                const r = new FileReader();
                r.onloadend = () => resolve(r.result.split(',')[1]);
                r.readAsDataURL(footerBlob);
            });

            // -------------------------------
            // Load Nile logo (static resource)
            // -------------------------------
            const logoResponse = await fetch('/resource/Nile_Logo_New');
            const logoBlob = await logoResponse.blob();
            const logoBase64 = await new Promise((resolve) => {
                const reader = new FileReader();
                reader.onloadend = () =>
                    resolve(reader.result.split(',')[1]);
                reader.readAsDataURL(logoBlob);
            });

            // -------------------------------
            // Table borders
            // -------------------------------
            const tableBorders = {
                top: { style: "single", size: 1, color: "CCCCCC" },
                bottom: { style: "single", size: 1, color: "CCCCCC" },
                left: { style: "single", size: 1, color: "CCCCCC" },
                right: { style: "single", size: 1, color: "CCCCCC" },
                insideHorizontal: { style: "single", size: 1, color: "DDDDDD" },
                insideVertical: { style: "single", size: 1, color: "DDDDDD" }
            };

            const options = {
                month: 'short', // 'short' for 'Jan', 'Feb', etc.
                day: 'numeric', // 'numeric' for '1', '22', etc.
                year: 'numeric' // 'numeric' for '2026'
            };

            const currencyFormatter = new Intl.NumberFormat('en-US', {
                minimumFractionDigits: 2,
                maximumFractionDigits: 2
            });

            const children = [];

            const noBorders = {
                top: { style: "none" },
                bottom: { style: "none" },
                left: { style: "none" },
                right: { style: "none" },
                insideHorizontal: { style: "none" },
                insideVertical: { style: "none" }
            };

            const noBordersInside = {
                insideHorizontal: { style: "none" },
                insideVertical: { style: "single", size: 1, color: "CCCCCC" },
                top: { style: "single", size: 1, color: "CCCCCC" },
                bottom: { style: "single", size: 1, color: "CCCCCC" },
                left: { style: "single", size: 1, color: "CCCCCC" },
                right: { style: "single", size: 1, color: "CCCCCC" }
            };


            // =================================================
            // HEADER
            // =================================================

            const proposalTitle = data.quote.SBQQ__Opportunity2__r?.Partner_Account__c
                ? "Partner Proposal"
                : "Customer Proposal";

            // ⭐ STEP 3: CREATE HEADER CHILDREN ARRAY ⭐
            const headerChildren = [];  // Empty array to start

            // ⭐ STEP 4: CONDITIONALLY ADD WATERMARK ⭐
            if (!isApproved && draftWatermarkBase64) {
                // Only add watermark if NOT approved AND watermark loaded successfully
                headerChildren.push(
                    new Paragraph({
                        children: [
                            new ImageRun({
                                data: draftWatermarkBase64,
                                transformation: {
                                    width: 700,
                                    height: 1000
                                },
                                floating: {
                                    horizontalPosition: {
                                        align: "center"
                                    },
                                    verticalPosition: {
                                        offset: 104400
                                    },
                                    behindDocument: true,
                                    allowOverlap: true,
                                    lockAnchor: false
                                }
                            })
                        ],
                        spacing: {
                            before: 0,
                            after: 0
                        }
                    })
                );
            }
            // ⭐ STEP 5: ALWAYS ADD REGULAR HEADER CONTENT ⭐
            // This is your existing header table - it ALWAYS gets added
            headerChildren.push(
                new Table({
                    width: { size: 100, type: WidthType.PERCENTAGE },
                    columnWidths: [2000, 4000, 2000],
                    borders: noBorders,
                    rows: [
                        new TableRow({
                            children: [
                                // LEFT: LOGO
                                new TableCell({
                                    borders: noBorders,
                                    children: [
                                        new Paragraph({
                                            children: [
                                                new ImageRun({
                                                    data: logoBase64,
                                                    transformation: {
                                                        width: 81,
                                                        height: 40
                                                    }
                                                })
                                            ],
                                            alignment: AlignmentType.LEFT
                                        })
                                    ]
                                }),
                                // CENTER: TITLE
                                new TableCell({
                                    borders: noBorders,
                                    children: [
                                        new Paragraph({
                                            children: [
                                                new TextRun({
                                                    text: proposalTitle,
                                                    bold: true,
                                                    color: "6A6FB5",
                                                    size: 28
                                                })
                                            ],
                                            alignment: AlignmentType.CENTER
                                        })
                                    ]
                                }),

                                // RIGHT: DATE
                                new TableCell({
                                    borders: noBorders,
                                    children: [
                                        new Paragraph({
                                            children: [
                                                new TextRun({
                                                    text: this.formatDate()
                                                })
                                            ],
                                            alignment: AlignmentType.RIGHT
                                        })
                                    ]
                                })
                            ]
                        })
                    ]
                })
            );

            // ⭐ STEP 6: ALWAYS ADD DIVIDER LINE ⭐
            headerChildren.push(
                new Paragraph({
                    border: {
                        bottom: {
                            style: "single",
                            size: 12,
                            color: "000000"
                        }
                    }
                }),
                new Paragraph({

                })
            );

            // ⭐ STEP 7: CREATE HEADER WITH CONDITIONAL CHILDREN ⭐
            const header = new Header({
                children: headerChildren  // Use the array we built conditionally
            });

            // =================================================
            // BODY — HEADER DETAILS
            // =================================================
            const labelValueRows = [
                ["Opportunity", data.quote.SBQQ__Opportunity2__r?.Name],
                ["Quote", data.quote.Name]
            ];

            // Conditional Partner / Customer row
            if (data.quote.SBQQ__Opportunity2__r?.Partner_Account__c) {
                labelValueRows.push([
                    "Partner",
                    data.quote.Partner_Name_Formula__c
                ]);
            } else {
                labelValueRows.push([
                    "Customer",
                    data.quote.SBQQ__Account__r?.Name
                ]);
            }


            const labelValueTable = new Table({
                width: { size: 10000, type: WidthType.PERCENTAGE },
                columnWidths: [2000, 5000],
                borders: noBorders,
                rows: labelValueRows.map(([label, value]) =>
                    new TableRow({
                        children: [
                            // LABEL
                            new TableCell({
                                borders: noBorders,
                                children: [
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: label })
                                        ]
                                    })
                                ]
                            }),

                            // VALUE
                            new TableCell({
                                borders: noBorders,
                                children: [
                                    new Paragraph({
                                        children: [
                                            new TextRun({
                                                text: value ?? "",
                                                bold: true
                                            })
                                        ]
                                    })
                                ]
                            })
                        ]
                    })
                )
            });

            children.push(labelValueTable);


            // =================================================
            // PRICING TABLE
            // =================================================
            children.push(
                new Paragraph({
                    children: [new TextRun({ text: "Pricing and Services Summary", underline: {} })],
                    spacing: { before: 200, after: 200 },
                })
            );

            const rows = [];

            rows.push(
                new TableRow({
                    children: [
                        "Product Name", "Location", "Start Date", "Term (mo)", "End Date",
                        "Qty", "Type", "ACV", "TCV"
                    ].map(h =>
                        new TableCell({
                            borders: tableBorders,
                            children: [
                                new Paragraph({
                                    children: [new TextRun({ text: h, bold: true })],
                                    alignment: AlignmentType.CENTER
                                })
                            ]
                        })
                    )
                })
            );

            data.lines.forEach(line => {
                rows.push(
                    new TableRow({
                        children: [
                            line.SBQQ__ProductName__c,
                            line.Location_Name__c,
                            //new Intl.DateTimeFormat('en-US', options).format(new Date(line.SBQQ__StartDate__c)),
                            this.formatDate(line.SBQQ__StartDate__c),
                            line.SBQQ__SubscriptionTerm__c,
                            //new Intl.DateTimeFormat('en-US', options).format(new Date(line.SBQQ__EndDate__c)),
                            this.formatDate(line.SBQQ__EndDate__c),
                            line.Quantity_Formula__c,
                            line.SBQQ__SubscriptionType__c,
                            currencyFormatter.format(line.ACV_Price__c ?? 0),
                            currencyFormatter.format(line.TCV_Price__c ?? 0)
                            // line.ACV_Price__c,
                            // line.TCV_Price__c
                        ].map((value, index) => {

                            let alignment = AlignmentType.LEFT;

                            // RIGHT align ACV & TCV
                            if (index === 2 || index === 3 || index === 4 || index === 5 || index === 6) {
                                alignment = AlignmentType.CENTER;
                            }

                            if (index === 7 || index === 8) {
                                alignment = AlignmentType.RIGHT;
                            }

                            return new TableCell({
                                children: [
                                    new Paragraph({
                                        children: [
                                            new TextRun({ text: String(value ?? "") })
                                        ],
                                        alignment: alignment
                                    })
                                ]
                            });
                        })
                    })
                );
            });


            children.push(
                new Table({
                    width: { size: 10000, type: WidthType.DXA },
                    layout: window.docx.TableLayoutType.FIXED,
                    columnWidths: [3000, 2000, 1600, 1000, 1600, 800, 1700, 1900, 2000],
                    borders: noBordersInside,
                    rows
                })
            );

            // =================================================
            // SUBSCRIPTION DETAILS (BULLETS)
            // =================================================
            children.push(
                new Paragraph({
                    children: [new TextRun({ text: "Subscription details", underline: {} })],
                    spacing: { before: 300, after: 200 }
                })
            );

            const subscriptionTable = new Table({
                width: {
                    size: 7000,
                    type: WidthType.DXA
                },
                layout: window.docx.TableLayoutType.FIXED,
                columnWidths: [4500, 2500],
                borders: noBorders,
                rows: [
                    ["Subscription Term (months)", data.quote.SBQQ__SubscriptionTerm__c],
                    ["Billing frequency", data.quote.SBQQ__BillingFrequency__c],
                    ["Payment terms (days)", data.quote.SBQQ__PaymentTerms__c],
                    ["Renewal Term (months)", data.quote.SBQQ__RenewalTerm__c]
                ].map(([label, value]) =>
                    new TableRow({
                        children: [
                            // LABEL
                            new TableCell({
                                borders: noBorders,
                                children: [
                                    new Paragraph({
                                        children: [
                                            new TextRun({
                                                text: "•    " + label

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
                                        children: [
                                            new TextRun({
                                                text: String(value ?? "")
                                            })
                                        ]
                                    })
                                ]
                            })
                        ]
                    })
                )
            });

            children.push(subscriptionTable);


            // =================================================
            // BOM (BULLETS)
            // =================================================

            const useBom = data.quote.Override_Pricing_Calculator__c === true;

            if (useBom) {

                children.push(
                    new Paragraph({
                        children: [new TextRun({ text: "Customer’s 1:1 BOM", underline: {} })],
                        spacing: { before: 300, after: 200 }
                    })
                );

                const bomRows = [
                    ["Access Point Wi-Fi 6", data.quote.NWA1000__c],
                    ["Access Point Wi-Fi 6E", data.quote.NWA1100__c],
                    ["Access Point Wi-Fi 6 Outdoor", data.quote.NWA1050__c],
                    ["Nile Access Point Wi-Fi 7 (indoor)", data.quote.NWA1200__c],
                    ["Nile Access Point Wi-Fi 7 (directional)", data.quote.NWA1250__c],
                    ["Access Switch s/G, 24-ports", data.quote.NSW100__c],
                    ["Access Switch s/G, 48-ports", data.quote.NSW200__c],
                    ["Access Switch m/G, 16-ports", data.quote.NSW250__c],
                    ["Access Switch m/G, 48-ports", data.quote.NSW1000__c],
                    ["Distribution Switch", data.quote.NSW1500__c],
                    ["Headend", data.quote.NHE1000__c],
                    ["Super Headend", data.quote.NHE2000__c],
                    ["Sensor", data.quote.NSE1000__c]
                ].filter(([_, q]) => q !== null && q !== undefined && Number(q) > 0);

                const bomTable = new Table({
                    width: {
                        size: 7000,
                        type: WidthType.DXA
                    },
                    layout: window.docx.TableLayoutType.FIXED,
                    columnWidths: [4500, 2500],
                    borders: noBorders,
                    rows: bomRows.map(([label, qty]) =>
                        new TableRow({
                            children: [
                                // LABEL + MANUAL BULLET (tight spacing)
                                new TableCell({
                                    borders: noBorders,
                                    children: [
                                        new Paragraph({
                                            children: [
                                                new TextRun({
                                                    text: "•    " + label   // 👈 manual bullet
                                                })
                                            ]
                                        })
                                    ]
                                }),

                                // VALUE (ALIGNED COLUMN)
                                new TableCell({
                                    borders: noBorders,
                                    children: [
                                        new Paragraph({
                                            children: [
                                                new TextRun({
                                                    text: String(qty)
                                                })
                                            ]
                                        })
                                    ]
                                })
                            ]
                        })
                    )
                });

                children.push(bomTable);

            } else {
                children.push(
                    new Paragraph({
                        children: [
                            new TextRun({
                                text: "Site Metrics",
                                underline: {}
                            })
                        ],
                        spacing: { before: 300, after: 200 }
                    })
                );

                const rows = [];

                rows.push(
                    new TableRow({
                        children: [
                            "#", "Location Name", "Building Type", "Sq Ft per Floor", "Number of Floors",
                            "Number of Closets per Floor", "Number of Wired Ports per Floor"
                        ].map(h =>
                            new TableCell({
                                borders: tableBorders,
                                children: [
                                    new Paragraph({
                                        children: [new TextRun({ text: h, bold: true })],
                                        alignment: AlignmentType.CENTER
                                    })
                                ]
                            })
                        )
                    })
                );

                data.linesUL.forEach(lineUL => {
                    rows.push(
                        new TableRow({
                            children: [
                                lineUL.UL_Sequence__c,
                                lineUL.Locations__r.Name,
                                lineUL.Locations__r.Building_Type__c,
                                currencyFormatter.format(lineUL.Locations__r.Sq_ft_per_Floor__c ?? 0),
                                // lineUL.Sqft_per_floor__c,
                                lineUL.Locations__r.Number_of_Floors__c,
                                lineUL.Locations__r.Number_of_Closets_per_floor__c,
                                lineUL.Locations__r.Wired_ports_per_floor__c
                            ].map((value, index) => {

                                let alignment = AlignmentType.CENTER;

                                // RIGHT align ACV & TCV
                                if (index === 2 || index === 3 || index === 4 || index === 5 || index === 6) {
                                    alignment = AlignmentType.CENTER;
                                }

                                // if (index === 7 || index === 8) {
                                //     alignment = AlignmentType.RIGHT;
                                // }

                                return new TableCell({
                                    //borders: tableBorders,
                                    children: [
                                        new Paragraph({
                                            children: [
                                                new TextRun({ text: String(value ?? "") })
                                            ],
                                            alignment: alignment
                                        })
                                    ]
                                });
                            })
                        })
                    );
                });


                children.push(
                    new Table({
                        width: { size: 10000, type: WidthType.DXA },
                        layout: window.docx.TableLayoutType.FIXED,
                        columnWidths: [300, 2000, 1600, 1000, 1600, 1900, 2000],
                        borders: noBordersInside,
                        rows
                    })
                );

            }

            // =================================================
            // TERMS
            // =================================================
            const agreementParagraphType = data.quote.SBQQ__Opportunity2__r?.Partner_Account__c
                ? "PARTNER"
                : "CUSTOMER";

            children.push(
                new Paragraph({
                    children: [new TextRun({ text: "Terms and Conditions", underline: {} })],
                    spacing: { before: 300, after: 200 }
                })
            );

            // • Price determination (wrapped into two lines like original)
            children.push(
                new Paragraph({
                    children: [
                        new TextRun({
                            text: "•    Price is determined based on the Service and Subscription term commitment outlined above, and the customer’s"
                        })
                    ]
                })
            );

            children.push(
                new Paragraph({
                    children: [
                        new TextRun({
                            text: "      provided site metrics or the listed custom-BOM. Any deviation from these factors would imply revisiting the pricing."
                        })
                    ]
                })
            );

            // • Currency
            children.push(
                new Paragraph({
                    children: [
                        new TextRun({
                            text: "•    Currency: US Dollar (USD)."
                        })
                    ]
                })
            );

            // • First invoice timing (wrapped)
            children.push(
                new Paragraph({
                    children: [
                        new TextRun({
                            text: "•    The first invoice will be generated upon the start of the Services term and will be issued on the 1st of the following"
                        })
                    ]
                })
            );

            children.push(
                new Paragraph({
                    children: [
                        new TextRun({
                            text: "      month."
                        })
                    ]
                })
            );

            // const expirationDate = data.quote.SBQQ__ExpirationDate__c
            //     ? new Date(data.quote.SBQQ__ExpirationDate__c).toLocaleDateString('en-US')
            //     : '';
            const expirationDate = data.quote.SBQQ__ExpirationDate__c
                ? this.formatDate(data.quote.SBQQ__ExpirationDate__c) : '';

            // • Proposal validity
            children.push(
                new Paragraph({
                    children: [
                        new TextRun({
                            text: `•    Proposal is valid until ${expirationDate}.`
                        })
                    ]
                })
            );

            // • Exclusions
            children.push(
                new Paragraph({
                    children: [
                        new TextRun({
                            text: "•    Price does not include cabling, or any other deployment services."
                        })
                    ]
                })
            );

            children.push(
                new Paragraph({
                    children: [
                        new TextRun({
                            text: "•    Price does not include customs, any applicable logistics costs, or any applicable taxes."
                        })
                    ]
                })
            );

            children.push(
                new Paragraph({
                    children: [
                        new TextRun({
                            text: "•    Price excludes any other infrastructure integration or migration dependencies that are not Nile's responsibilities."
                        })
                    ]
                })
            );

            // • Expedited shipping
            children.push(
                new Paragraph({
                    children: [
                        new TextRun({
                            text: "•    Expedited shipping is available at an additional cost."
                        })
                    ]
                })
            );

            // • Agreement with clickable hyperlink
            if (agreementParagraphType === "PARTNER") {
                children.push(
                    new Paragraph({
                        children: [
                            new TextRun({
                                text: "•    The Channel Partner will include in their proposal to the end-user a link to the Nile Master Subscription Agreement "
                            }),
                        ]
                    }),
                );

                children.push(
                    new Paragraph({
                        children: [
                            new TextRun({
                                text: "      found at "
                            }),
                            new TextRun({
                                text: "https://nilesecure.com/termsandconditions",
                                link: "https://nilesecure.com/termsandconditions",
                                underline: {},
                                color: "FF0092"
                            }),
                            new TextRun({
                                text: " ('Agreement')."
                            })
                        ]
                    })
                )
            } else {
                // Customer version
                children.push(
                    new Paragraph({
                        children: [
                            new TextRun({
                                text: "•    Nile Master Subscription Agreement found at "
                            }),
                            new TextRun({
                                text: "https://nilesecure.com/termsandconditions",
                                link: "https://nilesecure.com/termsandconditions",
                                underline: {},
                                color: "FF0092"
                            }),
                            new TextRun({
                                text: " ('Agreement')."
                            })
                        ]
                    })
                );
            }

            // Closing line (no bullet, as in original)
            children.push(
                new Paragraph({
                    spacing: { before: 200 },
                    children: [
                        new TextRun({
                            text: "Please review the proposal and let us know if you have any questions or if you would like to discuss it further."
                        })
                    ]
                })
            );

            children.push(new Paragraph({
                spacing: { before: 150 } // pushes content down
            }));

            children.push(
                new Paragraph("Best,"),
                new Paragraph(data.quote.SBQQ__SalesRep__r?.Name ?? ""),
                new Paragraph(data.quote.SBQQ__SalesRep__r?.Title ?? ""),
                new Paragraph(data.quote.SBQQ__SalesRep__r?.Email ?? ""),
                new Paragraph(data.quote.SBQQ__SalesRep__r?.Phone ?? "")
            );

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

            // =================================================
            // DOCUMENT
            // =================================================
            const doc = new Document({
                styles: {
                    default: {
                        document: {
                            run: {
                                font: "Aptos",
                                size: 20
                            }
                        }
                    }
                },
                numbering: {
                    config: [
                        {
                            reference: "bullet-list",
                            levels: [
                                {
                                    level: 0,
                                    format: "bullet",
                                    text: "•",
                                    alignment: AlignmentType.LEFT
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
                                top: 720,
                                bottom: 720,
                                left: 720,
                                right: 720,
                                header: 432,
                                footer: 50
                            }
                        }
                    },
                    children
                }]
            });

            // =================================================
            // DOWNLOAD + SAVE
            // =================================================
            const base64 = await Packer.toBase64String(doc);
            let fileName = '';
            let message = '';


            // if (agreementParagraphType === "PARTNER") {
            //     //  fileName = `Nile_Partner_Proposal_${data.quote.Name}`;
            //     fileName = `Nile_Partner_Proposal_Draft_${data.quote.Name}_${this.formatDate()}`;
            //     message = mode === 'download'
            //         ? 'Partner Proposal downloaded successfully.'
            //         : mode === 'attach'
            //             ? 'Partner Proposal attached to record successfully.'
            //             : 'Partner Proposal generated and saved.';
            // } else {
            //     //  fileName = `Nile_Customer_Proposal_${data.quote.Name}`;
            //     fileName = `Nile_Customer_Proposal_Draft_${data.quote.Name}_${this.formatDate()}`;
            //     message = mode === 'download'
            //         ? 'Customer Proposal downloaded successfully.'
            //         : mode === 'attach'
            //             ? 'Customer Proposal attached to record successfully.'
            //             : 'Customer Proposal generated and saved.';
            // }
            const draftSuffix = data.quote.ApprovalStatus__c === 'Approved' ? '' : 'Draft_';

            if (agreementParagraphType === "PARTNER") {
                fileName = `Nile_Partner_Proposal_${draftSuffix}${data.quote.Name}_${this.formatDateName()}`;
                message = mode === 'download'
                    ? 'Partner Proposal downloaded successfully.'
                    : mode === 'attach'
                        ? 'Partner Proposal attached to record successfully.'
                        : 'Partner Proposal generated and saved.';
            } else {
                fileName = `Nile_Customer_Proposal_${draftSuffix}${data.quote.Name}_${this.formatDateName()}`;
                message = mode === 'download'
                    ? 'Customer Proposal downloaded successfully.'
                    : mode === 'attach'
                        ? 'Customer Proposal attached to record successfully.'
                        : 'Customer Proposal generated and saved.';
            }

            if (mode === 'download' || mode === 'both') {
                const link = document.createElement('a');
                link.href =
                    'data:application/vnd.openxmlformats-officedocument.wordprocessingml.document;base64,' +
                    base64;
                link.download = fileName + '.docx';
                link.click();
            }

            if (mode === 'attach' || mode === 'both') {
                await saveWordFile({
                    quoteId: this.recordId,
                    fileName,
                    base64Data: base64
                });
            }



            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: message,
                    variant: 'success'
                })
            );

            this.dispatchEvent(new CloseActionScreenEvent());

        } catch (e) {
            console.error(e);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Failed to generate proposal',
                    variant: 'error'
                })
            );
        } finally {
            this.isLoading = false;
        }
    }

    formatDate(dateInput = new Date()) {
        return new Intl.DateTimeFormat('en-US', {
            month: 'short',
            day: '2-digit',
            year: 'numeric'
        }).format(new Date(dateInput));
    }

    formatDateName() {
        const date = new Date();
        const year = date.getFullYear();
        const month = String(date.getMonth() + 1).padStart(2, '0');
        const day = String(date.getDate()).padStart(2, '0');
        return `${year}-${month}-${day}`; // gives "2026-05-22"
    }
}