import { LightningElement, api, wire, track } from 'lwc';
import { CurrentPageReference, NavigationMixin } from 'lightning/navigation';
import getQuoteLines from '@salesforce/apex/QuoteUtil.getQuoteLines';
//import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import XLSX from '@salesforce/resourceUrl/xlsx';
import { loadScript } from 'lightning/platformResourceLoader';
//import jsPDFResource from '@salesforce/resourceUrl/jsPDF';
import JSPDF from '@salesforce/resourceUrl/jsPDFLibrary';
// Excel Email imports
import getUsersForLookup from '@salesforce/apex/QuoteUtil.getUsersForLookup';
import sendQuoteEmail from '@salesforce/apex/QuoteUtil.sendQuoteEmail';
// PDF Email imports 
import getPdfUsersForLookup from '@salesforce/apex/QuoteUtil.getPdfUsersForLookup';
import sendPdfQuoteEmail from '@salesforce/apex/QuoteUtil.sendPdfQuoteEmail';

export default class QuoteLinesView extends NavigationMixin(LightningElement) {
    @api recordId;

    quoteLines = [];
    parentLines = [];
    originalParentLines = [];
    childLinesMap = new Map();
    expandedRows = new Set();
    quoteName = '';
    accountName = '';
    subtotal = 0;
    isLoading = true;
    error;
    @track includeZeroQuantity = false;

    isPdfEmailModalOpen = false;
    @track selectedPdfUsers = [];
    @track pdfUserSearchTerm = '';
    @track allPdfUserOptions = [];
    @track filteredPdfUserOptions = [];
    @track showPdfResults = false;
    @track pdfEmailSubject = '';
    @track pdfEmailBody = '';
    pdfBase64 = null;
    pdfFileName = null;
    isPdfSending = false;

    sortedBy = '';
    sortDirection = 'asc';

    // modal state and lookup
    isEmailModalOpen = false;

    @track notifications = [];
    hasSforceOne = false;

    // userOptions = [];        // combobox options { label, value }
    // toUserId = '';           // selected user Id

    @track selectedUsers = [];  // Array of selected user objects
    @track userSearchTerm = '';
    @track isUserSearchOpen = false;
    @track allUserOptions = [];  // Store all users for filtering
    @track filteredUserOptions = [];
    @track showResults = false;

    @track emailSubject = '';       // filled from custom metadata
    @track emailBody = '';          // filled from custom metadata (HTML allowed)
    isSending = false;

    // to hold generated excel base64 and filename so Send can attach
    excelBase64 = null;
    excelFileName = null;

    @track canSendEmail = false;
    @track canSendPDFEmail = false;

    get hasSelectedUsers() {
        return this.selectedUsers && this.selectedUsers.length > 0;
    }

    get hasFilteredUsers() {
        return this.filteredUserOptions && this.filteredUserOptions.length > 0;
    }

    // Disable Send button if no users are selected
    get disableSend() {
        return this.isSending || !this.selectedUsers || this.selectedUsers.length === 0 || !this.emailBody || !this.emailSubject;
    }

    get hasSelectedPdfUsers() {
        return this.selectedPdfUsers && this.selectedPdfUsers.length > 0;
    }

    get hasFilteredPdfUsers() {
        return this.filteredPdfUserOptions && this.filteredPdfUserOptions.length > 0;
    }

    get disablePdfSend() {
        return this.isPdfSending || !this.selectedPdfUsers || this.selectedPdfUsers.length === 0 || !this.pdfEmailBody || !this.pdfEmailSubject;
    }


    get allQuoteLines() {
        const displayList = [];

        this.parentLines.forEach(parent => {
            // Add parent
            const parentCopy = { ...parent };
            parentCopy.rowClass = parent.hasChildren ? 'parent-row has-children' : 'parent-row';
            parentCopy.productClass = 'product-cell parent-product';
            parentCopy.expandIcon = this.expandedRows.has(parent.Id)
                ? 'utility:chevrondown'
                : 'utility:chevronright';
            parentCopy.typeClass = this.getTypeClass(parent.SBQQ__SubscriptionType__c);
            displayList.push(parentCopy);

            // Add ALL children (both zero and non-zero quantity)
            if (this.childLinesMap.has(parent.Id)) {
                const children = this.childLinesMap.get(parent.Id);

                // Separate children by quantity
                const nonZeroChildren = children.filter(child =>
                    child.SBQQ__Quantity__c && child.SBQQ__Quantity__c > 0
                );
                const zeroChildren = children.filter(child =>
                    !child.SBQQ__Quantity__c || child.SBQQ__Quantity__c === 0
                );

                // First add non-zero quantity children
                nonZeroChildren.forEach(child => {
                    const childCopy = { ...child };
                    childCopy.level = 1;
                    childCopy.displayNumber = '';
                    childCopy.rowClass = 'child-row';
                    childCopy.productClass = 'product-cell child-product';
                    childCopy.typeClass = this.getTypeClass(child.SBQQ__SubscriptionType__c);
                    displayList.push(childCopy);
                });

                // Then add zero quantity children
                zeroChildren.forEach(child => {
                    const childCopy = { ...child };
                    childCopy.level = 1;
                    childCopy.displayNumber = '';
                    childCopy.rowClass = 'child-row';
                    childCopy.productClass = 'product-cell child-product';
                    childCopy.typeClass = this.getTypeClass(child.SBQQ__SubscriptionType__c);
                    displayList.push(childCopy);
                });
            }
        });

        return displayList;
    }

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            this.recordId = currentPageReference.state.recordId;
        }
    }
    xlsxJs;
    connectedCallback() {
        this.userhasAccesstoSendEmail();
        this.userhasAccesstoSendPDFEmail();
        this.checkSforceOneAvailability();
        loadScript(this, JSPDF)
            .then(() => {

                console.log('success pdf lib');
                console.log(window.jspdf);
                //this.xlsxJs = window.JSPDF;

            })
            .catch(error => {
                console.log(error);
                console.error('Error loading PDF library', error);
            });
        loadScript(this, XLSX)
            .then(() => {
                console.log('success XLSX lib');

            })
            .catch(error => {
                console.error('Error loading XLSX library', error);
            });


    }


    @wire(getQuoteLines, { quoteId: '$recordId' })
    wiredQuoteLines({ error, data }) {
        this.isLoading = true;
        if (data) {
            this.quoteName = data.quoteName;
            this.accountName = data.accountName;
            //this.subtotal = data.subtotal;
            this.processQuoteLines(data.quoteLines);
            this.isLoading = false;
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.isLoading = false;
            this.showToast('Error', 'Error loading quote lines', 'error');
        }
    }
    handleIncludeZeroQuantityChange(event) {
        this.includeZeroQuantity = event.target.checked;
        this.buildDisplayList(); // rebuild UI based on the toggle
    }

    processQuoteLines(lines) {
        let rowNum = 1;
        this.childLinesMap = new Map();
        this.parentLines = [];

        // First pass: identify parent and child lines
        lines.forEach(line => {
            const processedLine = {
                ...line,
                productName: line.SBQQ__Product__r?.Name || '',
                locationName: line.Locations__r?.Name || '',
                isOptional: line.SBQQ__Optional__c,
                isChild: false,
                hasChildren: false,
                level: 0,
                displayNumber: '',
                hasDiscount: line.SBQQ__Discount__c > 0,
                discountDisplay: line.SBQQ__Discount__c ? line.SBQQ__Discount__c.toFixed(2) : '0.00'
            };

            if (line.SBQQ__RequiredBy__c) {
                // This is a child line
                processedLine.isChild = true;
                if (!this.childLinesMap.has(line.SBQQ__RequiredBy__c)) {
                    this.childLinesMap.set(line.SBQQ__RequiredBy__c, []);
                }
                this.childLinesMap.get(line.SBQQ__RequiredBy__c).push(processedLine);
            } else {
                // This is a parent line
                processedLine.displayNumber = rowNum;
                processedLine.rowNumber = rowNum++;
                this.parentLines.push(processedLine);
            }
        });

        // Mark parent lines that have children and expand them by default
        this.parentLines.forEach(parent => {
            this.subtotal += parent.TCV_Price__c;
            if (this.childLinesMap.has(parent.Id)) {
                parent.hasChildren = true;
                // Expand all parent lines by default
                this.expandedRows.add(parent.Id);
            }
        });
        this.originalParentLines = [...this.parentLines];
        // Build the display list
        this.buildDisplayList();
    }

    buildDisplayList() {
        const displayList = [];

        this.parentLines.forEach(parent => {
            // Skip parent if parent itself has zero quantity and checkbox is unchecked
            if (!this.includeZeroQuantity && (!parent.SBQQ__Quantity__c || parent.SBQQ__Quantity__c === 0)) {
                return;
            }

            // Add parent
            parent.rowClass = parent.hasChildren ? 'parent-row has-children' : 'parent-row';
            parent.productClass = 'product-cell parent-product';
            parent.expandIcon = this.expandedRows.has(parent.Id)
                ? 'utility:chevrondown'
                : 'utility:chevronright';
            parent.typeClass = this.getTypeClass(parent.SBQQ__SubscriptionType__c);
            displayList.push(parent);



            // Add children if expanded
            if (this.expandedRows.has(parent.Id) && this.childLinesMap.has(parent.Id)) {
                const children = this.childLinesMap.get(parent.Id);

                // Separate children by quantity (non-zero first, then zero)
                const nonZeroChildren = children.filter(child =>
                    child.SBQQ__Quantity__c && child.SBQQ__Quantity__c > 0
                );
                const zeroChildren = children.filter(child =>
                    !child.SBQQ__Quantity__c || child.SBQQ__Quantity__c === 0
                );

                // First add non-zero quantity children
                nonZeroChildren.forEach(child => {
                    child.level = 1;
                    child.displayNumber = '';
                    child.rowClass = 'child-row';
                    child.productClass = 'product-cell child-product';
                    child.typeClass = this.getTypeClass(child.SBQQ__SubscriptionType__c);
                    displayList.push(child);
                });

                // Then add zero quantity children (only if includeZeroQuantity is true)
                if (this.includeZeroQuantity) {
                    zeroChildren.forEach(child => {
                        child.level = 1;
                        child.displayNumber = '';
                        child.rowClass = 'child-row';
                        child.productClass = 'product-cell child-product';
                        child.typeClass = this.getTypeClass(child.SBQQ__SubscriptionType__c);
                        displayList.push(child);
                    });
                }
            }
        });

        this.quoteLines = displayList;
    }

    handleSort(event) {
        const fieldName = event.currentTarget.dataset.field;
        const sortDirection = this.sortedBy === fieldName && this.sortDirection === 'asc' ? 'desc' : 'asc';

        this.sortedBy = fieldName;
        this.sortDirection = sortDirection;

        this.sortData(fieldName, sortDirection);

        // Update UI to show active sort
        setTimeout(() => {
            this.updateSortUI(fieldName, sortDirection);
        }, 0);
    }

    updateSortUI(fieldName, direction) {
        const headers = this.template.querySelectorAll('.sortable');
        headers.forEach(header => {
            header.classList.remove('sorted-asc', 'sorted-desc');
            if (header.dataset.field === fieldName) {
                header.classList.add(`sorted-${direction}`);
            }
        });
    }

    sortData(fieldName, direction) {
        // Map display field names to actual field names
        const fieldMap = {
            'productName': 'productName',
            'locationName': 'locationName',
            'SBQQ__StartDate__c': 'SBQQ__StartDate__c',
            'SBQQ__EffectiveSubscriptionTerm__c': 'SBQQ__EffectiveSubscriptionTerm__c',
            'SBQQ__EndDate__c': 'SBQQ__EndDate__c',
            'AP_Density__c': 'AP_Density__c',
            'SBQQ__Quantity__c': 'SBQQ__Quantity__c',
            'SBQQ__SubscriptionType__c': 'SBQQ__SubscriptionType__c',
            'SBQQ__ListPrice__c': 'SBQQ__ListPrice__c',
            'SBQQ__Discount__c': 'SBQQ__Discount__c',
            'ACV_Price__c': 'ACV_Price__c',
            'TCV_Price__c': 'TCV_Price__c'
        };

        const field = fieldMap[fieldName];
        const reverse = direction === 'desc' ? -1 : 1;

        // Sort only parent lines
        this.parentLines.sort((a, b) => {
            let aVal = a[field] || '';
            let bVal = b[field] || '';

            // Handle null/undefined values
            if (aVal === null || aVal === undefined) aVal = '';
            if (bVal === null || bVal === undefined) bVal = '';

            // Convert to lowercase for string comparison
            if (typeof aVal === 'string') aVal = aVal.toLowerCase();
            if (typeof bVal === 'string') bVal = bVal.toLowerCase();

            return aVal > bVal ? reverse : aVal < bVal ? -reverse : 0;
        });

        // Rebuild display list with sorted parents
        this.buildDisplayList();
    }

    getTypeClass(subscriptionType) {
        if (!subscriptionType) return '';

        const typeMap = {
            'Renewable': 'type-badge renewable',
            'One-time': 'type-badge onetime',
            'Subscription': 'type-badge subscription',
            'RENEWABLE': 'type-badge renewable'
        };

        return typeMap[subscriptionType] || 'type-badge';
    }

    handleToggleExpand(event) {
        event.stopPropagation();
        const lineId = event.currentTarget.dataset.id;

        if (this.expandedRows.has(lineId)) {
            this.expandedRows.delete(lineId);
        } else {
            this.expandedRows.add(lineId);
        }

        this.buildDisplayList();
    }

    handleClose() {
        window.location.href = '/' + this.recordId;

    }

    showToast(title, message, variant) {
        // Try sforce.one first
        if (this.hasSforceOne) {
            try {
                sforce.one.showToast({
                    title: title,
                    message: message,
                    type: variant, // 'success', 'error', 'warning', 'info'
                    duration: 5000
                });
                return; // Success, exit early
            } catch (e) {
                console.warn('sforce.one.showToast failed, using fallback', e);
            }
        }

        // Fallback to custom notification
        this.showCustomNotification(title, message, variant);
    }



    get formattedSubtotal() {
        const formatted = new Intl.NumberFormat('en-US', {
            style: 'currency',
            currency: 'USD',
            minimumFractionDigits: 2,
            maximumFractionDigits: 2
        }).format(this.subtotal || 0);

        console.log('Formatted Subtotal:', formatted);
        return formatted;
    }


    get totalLines() {
        return this.parentLines.length;
    }

    handleResetOrder() {
        this.sortedBy = '';
        this.sortDirection = 'asc';
        this.parentLines = [...this.originalParentLines];
        this.buildDisplayList();
        this.updateSortUI('', 'asc');
    }

    // Replace your current handleExportExcel with this async version
    async handleExportExcel(event, forEmail = false) {
        if (event) {
            try {
                event.preventDefault();
                event.stopPropagation();
            } catch (e) {
                // ignore
            }
        }

        try {
            const XLSX = window.XLSX;

            // Use allQuoteLines getter which includes all children sorted properly
            const allLines = this.allQuoteLines;

            if (!allLines || allLines.length === 0) {
                if (!forEmail) this.showToast('No Data', 'There are no quote lines to export.', 'warning');
                return null;
            }

            // === Define headers ===
            const headers = [
                'Product Name',
                'Location',
                'Start Date',
                'Sub Term',
                'End Date',
                'AP Density',
                'Qty',
                'Type',
                'Disc %',
                'ACV',
                'TCV'
            ];

            // === Prepare data ===
            const data = [headers];
            allLines.forEach(line => {
                const row = [
                    line.productName || '',
                    line.locationName || '',
                    line.SBQQ__StartDate__c || '',
                    line.SBQQ__EffectiveSubscriptionTerm__c || '',
                    line.SBQQ__EndDate__c || '',
                    line.AP_Density__c || '',
                    line.SBQQ__Quantity__c || '',
                    line.SBQQ__SubscriptionType__c || '',
                    line.SBQQ__Discount__c || '',
                    line.ACV_Price__c || '',
                    line.TCV_Price__c || ''
                ];
                data.push(row);
            });

            // === Add subtotal row ===
            const subtotalRow = new Array(headers.length).fill('');
            subtotalRow[10] = 'Subtotal: ' + this.formattedSubtotal;
            data.push(subtotalRow);

            // === Create worksheet ===
            const worksheet = XLSX.utils.aoa_to_sheet(data);

            // === Define styles ===
            const headerStyle = {
                font: { bold: true, color: { rgb: "FFFFFF" } },
                fill: { fgColor: { rgb: "0176D3" } },
                alignment: { horizontal: "center", vertical: "center" },
                border: {
                    top: { style: "thin", color: { rgb: "000000" } },
                    bottom: { style: "thin", color: { rgb: "000000" } },
                    left: { style: "thin", color: { rgb: "000000" } },
                    right: { style: "thin", color: { rgb: "000000" } }
                }
            };

            const styleLocation = { color: "1E40AF" };
            const styleSubTerm = { color: "3730A3" };
            const styleRenewable = { color: "065F46" };
            const styleOneTime = { color: "9F1239" };
            const styleDiscount = { color: "DC2626" };
            const styleACV = { color: "059669" };
            const styleTCV = { color: "FF0092" };

            const bgYellow = "FFF9DB"; // quote line background
            const bgCyan = "cde8f7";   // line item background

            const cellBorder = {
                top: { style: "thin", color: { rgb: "000000" } },
                bottom: { style: "thin", color: { rgb: "000000" } },
                left: { style: "thin", color: { rgb: "000000" } },
                right: { style: "thin", color: { rgb: "000000" } }
            };

            // === Apply Header Styles ===
            headers.forEach((_, i) => {
                const cellAddr = XLSX.utils.encode_cell({ r: 0, c: i });
                if (!worksheet[cellAddr]) worksheet[cellAddr] = {};
                worksheet[cellAddr].s = headerStyle;
            });

            // === Apply Conditional Row Styles ===
            for (let r = 1; r < data.length - 1; r++) { // exclude subtotal row
                const row = data[r];
                const acvValue = row[9];
                const tcvValue = row[10];
                const isQuoteLine = (acvValue !== '' && acvValue != null) || (tcvValue !== '' && tcvValue != null);

                for (let c = 0; c < headers.length; c++) {
                    const cellAddr = XLSX.utils.encode_cell({ r, c });
                    if (!worksheet[cellAddr]) continue;

                    let fontColor = "000000";

                    switch (c) {
                        case 1: fontColor = styleLocation.color; break;
                        case 3: fontColor = styleSubTerm.color; break;
                        case 7:
                            const val = (row[c] || '').toLowerCase();
                            if (val === 'renewable') fontColor = styleRenewable.color;
                            else if (val === 'one-time') fontColor = styleOneTime.color;
                            break;
                        case 8: fontColor = styleDiscount.color; break;
                        case 9: fontColor = styleACV.color; break;
                        case 10: fontColor = styleTCV.color; break;
                    }

                    const bgColor = isQuoteLine ? bgYellow : bgCyan;

                    worksheet[cellAddr].s = {
                        fill: { fgColor: { rgb: bgColor } },
                        font: { color: { rgb: fontColor } },
                        alignment: { vertical: "center", horizontal: "center" },
                        border: cellBorder
                    };
                }
            }

            // === Style Subtotal Row ===
            const subtotalRowIndex = data.length - 1;
            const subtotalColIndex = 10;
            const cellAddr = XLSX.utils.encode_cell({ r: subtotalRowIndex, c: subtotalColIndex });

            if (worksheet[cellAddr]) {
                worksheet[cellAddr].s = {
                    font: { bold: true, color: { rgb: "FFFFFF" } },
                    fill: { fgColor: { rgb: "059669" } },
                    alignment: { horizontal: "center", vertical: "center" },
                    border: cellBorder
                };
            }

            // === Calculate max width per column ===
            const colWidths = headers.map((header, colIndex) => {
                let maxLength = header.length;

                for (let i = 1; i < data.length; i++) {
                    const cellValue = data[i][colIndex];
                    if (cellValue != null) {
                        const length = cellValue.toString().length;
                        if (length > maxLength) maxLength = length;
                    }
                }

                return { wch: Math.min(maxLength + 4, 60) };
            });

            worksheet['!cols'] = colWidths;

            // === Create Workbook ===
            const workbook = XLSX.utils.book_new();
            let quoteNumber = '';
            if (this.quoteName) {
                const match = this.quoteName.match(/Q-(\d+)/i);
                if (match && match[1]) quoteNumber = match[1];
            }
            const sheetName = `QuoteLines-${quoteNumber}`.substring(0, 31);
            XLSX.utils.book_append_sheet(workbook, worksheet, sheetName);

            // === Write workbook as base64 ===
            const wbout = XLSX.write(workbook, { bookType: 'xlsx', type: 'base64' });
            const fileName = quoteNumber ? `Quote_${quoteNumber}.xlsx` : `Quote_Export.xlsx`;

            // Save base64 + filename for reuse (email modal)
            this.excelBase64 = wbout;
            this.excelFileName = fileName;

            if (forEmail) {
                // return base64 + filename to caller (openEmailModal will await this)
                return { base64: wbout, fileName };
            }

            // === Normal download flow (existing behaviour) ===
            const dataUrl = 'data:application/vnd.openxmlformats-officedocument.spreadsheetml.sheet;base64,' + wbout;
            const link = document.createElement('a');
            link.href = dataUrl;
            link.download = fileName;
            document.body.appendChild(link);

            // small delay so data url is ready in some browsers
            setTimeout(() => {
                link.click();
                document.body.removeChild(link);
            }, 1000);

            this.showToast('Success', 'Quote Lines exported successfully.', 'success');

            return { base64: wbout, fileName }; // also return for completeness
        } catch (error) {
            console.error('Error exporting quote lines:', error);
            if (!forEmail) this.showToast('Error', 'Something went wrong while exporting.', 'error');
            return null;
        }
    }

    // handleExportPdf(event) {
    //     if (event) {
    //         event.preventDefault();
    //         event.stopPropagation();
    //     }

    //     try {
    //         const { jsPDF } = window.jspdf;

    //         const doc = new jsPDF({
    //             orientation: 'portrait',
    //             unit: 'mm',
    //             format: 'a4'
    //         });

    //         // Use buildDisplayList logic to respect includeZeroQuantity filter
    //         const displayList = [];

    //         this.parentLines.forEach(parent => {
    //             // Skip parent if parent itself has zero quantity and checkbox is unchecked
    //             if (!this.includeZeroQuantity && (!parent.SBQQ__Quantity__c || parent.SBQQ__Quantity__c === 0)) {
    //                 return;
    //             }

    //             // Add parent with proper formatting
    //             const parentCopy = { ...parent };
    //             parentCopy.rowClass = parent.hasChildren ? 'parent-row has-children' : 'parent-row';
    //             parentCopy.productClass = 'product-cell parent-product';
    //             parentCopy.typeClass = this.getTypeClass(parent.SBQQ__SubscriptionType__c);
    //             displayList.push(parentCopy);

    //             // Add children based on includeZeroQuantity filter
    //             if (this.childLinesMap.has(parent.Id)) {
    //                 const children = this.childLinesMap.get(parent.Id);

    //                 // Separate children by quantity (non-zero first, then zero)
    //                 const nonZeroChildren = children.filter(child =>
    //                     child.SBQQ__Quantity__c && child.SBQQ__Quantity__c > 0
    //                 );
    //                 const zeroChildren = children.filter(child =>
    //                     !child.SBQQ__Quantity__c || child.SBQQ__Quantity__c === 0
    //                 );

    //                 // First add non-zero quantity children
    //                 nonZeroChildren.forEach(child => {
    //                     const childCopy = { ...child };
    //                     childCopy.level = 1;
    //                     childCopy.displayNumber = '';
    //                     childCopy.rowClass = 'child-row';
    //                     childCopy.productClass = 'product-cell child-product';
    //                     childCopy.typeClass = this.getTypeClass(child.SBQQ__SubscriptionType__c);
    //                     displayList.push(childCopy);
    //                 });

    //                 // Then add zero quantity children (only if includeZeroQuantity is true)
    //                 if (this.includeZeroQuantity) {
    //                     zeroChildren.forEach(child => {
    //                         const childCopy = { ...child };
    //                         childCopy.level = 1;
    //                         childCopy.displayNumber = '';
    //                         childCopy.rowClass = 'child-row';
    //                         childCopy.productClass = 'product-cell child-product';
    //                         childCopy.typeClass = this.getTypeClass(child.SBQQ__SubscriptionType__c);
    //                         displayList.push(childCopy);
    //                     });
    //                 }
    //             }
    //         });

    //         const allLines = displayList;

    //         console.log('==allLines===+' + JSON.stringify(allLines));

    //         if (!allLines || allLines.length === 0) {
    //             this.showToast('No Data', 'There are no quote lines to export.', 'warning');
    //             return;
    //         }

    //         // === Helper function to format currency ===
    //         const formatCurrency = (value) => {
    //             if (value === null || value === undefined || value === '') {
    //                 return '';
    //             }
    //             const numValue = parseFloat(value);
    //             if (isNaN(numValue)) {
    //                 return '';
    //             }
    //             return '$' + numValue.toLocaleString('en-US', {
    //                 minimumFractionDigits: 2,
    //                 maximumFractionDigits: 2
    //             });
    //         };

    //         // === Define headers ===
    //         const headers = [
    //             'Product Name',
    //             'Location',
    //             'Start Date',
    //             'Sub Term',
    //             'End Date',
    //             'AP Density',
    //             'Qty',
    //             'Type',
    //             'Disc %',
    //             'ACV',
    //             'TCV'
    //         ];

    //         // === Column widths for A4 portrait ===
    //         // Adjusted: reduced some columns to give more space to TCV
    //         const colWidths = [28, 18, 19, 10, 19, 11, 11, 16, 11, 23, 23];
    //         const startX = 10;
    //         let startY = 30;
    //         const defaultRowHeight = 7;
    //         const pageHeight = 297;

    //         // === Color definitions (RGB) ===
    //         const colors = {
    //             headerBg: [1, 118, 211],
    //             headerText: [255, 255, 255],
    //             location: [30, 64, 175],
    //             subTerm: [55, 48, 163],
    //             renewable: [6, 95, 70],
    //             oneTime: [159, 18, 57],
    //             discount: [220, 38, 38],
    //             acv: [5, 150, 105],
    //             tcv: [255, 0, 146],
    //             quoteLine: [255, 249, 219],
    //             lineItem: [239, 246, 255],
    //             black: [0, 0, 0],
    //             border: [0, 0, 0],
    //             subtotalBg: [4, 120, 87],
    //             // Badge backgrounds
    //             termBadgeBg: [224, 231, 255],
    //             qtyBadgeBg: [243, 244, 246],
    //             discountBadgeBg: [254, 243, 199],
    //             renewableBadgeBg: [209, 250, 229],
    //             onetimeBadgeBg: [252, 231, 243]
    //         };

    //         // Helper function for rounded rectangle
    //         const roundedRect = (x, y, width, height, radius) => {
    //             doc.roundedRect(x, y, width, height, radius, radius, 'F');
    //         };

    //         // Helper function to add page header
    //         const addPageHeader = () => {
    //             doc.setFontSize(16);
    //             doc.setFont('helvetica', 'bold');
    //             doc.text('Quote Lines Export', startX, 15);
    //             doc.setFontSize(9);
    //             doc.setFont('helvetica', 'normal');
    //             doc.text(`Generated: ${new Date().toLocaleDateString('en-US')}`, startX, 22);
    //         };

    //         // Helper function to split text
    //         const splitText = (text, maxWidth) => {
    //             doc.setFontSize(7);
    //             const lines = doc.splitTextToSize(text, maxWidth - 2);
    //             return lines;
    //         };

    //         // Helper function to draw badge (for Sub Term, Qty, Disc %, Type)
    //         const drawBadge = (x, y, width, height, text, bgColor, textColor, isBold = false) => {
    //             // Set font first to calculate text width accurately
    //             doc.setFont('helvetica', isBold ? 'bold' : 'normal');
    //             doc.setFontSize(6.5);

    //             // Calculate badge width with proper padding (2mm on each side = 4mm total)
    //             const textWidth = doc.getTextWidth(text);
    //             const minBadgeWidth = 8; // Minimum width for small values
    //             const calculatedWidth = textWidth + 4; // Add 4mm total padding (2mm each side)
    //             const badgeWidth = Math.max(minBadgeWidth, Math.min(width - 2, calculatedWidth));

    //             const badgeHeight = height - 2;
    //             const badgeX = x + (width - badgeWidth) / 2;
    //             const badgeY = y + 1;
    //             const radius = 1.5; // Rounded corners

    //             // Draw rounded badge background
    //             doc.setFillColor(...bgColor);
    //             roundedRect(badgeX, badgeY, badgeWidth, badgeHeight, radius);

    //             // Draw badge text (centered in badge)
    //             doc.setTextColor(...textColor);
    //             const textX = badgeX + (badgeWidth - textWidth) / 2;
    //             const textY = badgeY + badgeHeight / 2 + 1.2;
    //             doc.text(text, textX, textY);
    //         };

    //         // Helper function to draw cell
    //         const drawCell = (x, y, width, height, text, bgColor, textColor, isBold = false, isProductName = false, wrapText = false, isCurrency = false) => {
    //             doc.setFillColor(...bgColor);
    //             doc.rect(x, y, width, height, 'F');

    //             doc.setTextColor(...textColor);
    //             doc.setFont('helvetica', isBold ? 'bold' : 'normal');
    //             // Use smaller font for currency columns to fit larger values
    //             doc.setFontSize(isCurrency ? 6 : 7);

    //             if ((isProductName || wrapText) && text.length > 0) {
    //                 const lines = splitText(text, width);
    //                 const lineHeight = 2.5;
    //                 const startTextY = y + (height - (lines.length * lineHeight)) / 2 + 2;

    //                 lines.forEach((line, index) => {
    //                     const textWidth = doc.getTextWidth(line);
    //                     const textX = x + (width - textWidth) / 2;
    //                     const textY = startTextY + (index * lineHeight);
    //                     doc.text(line, textX, textY);
    //                 });

    //                 return lines.length * 2.5 + 2;
    //             } else {
    //                 const maxChars = Math.floor(width / 1.8);
    //                 const displayText = text.length > maxChars ? text.substring(0, maxChars - 2) + '..' : text;

    //                 const textWidth = doc.getTextWidth(displayText);
    //                 const textX = x + (width - textWidth) / 2;
    //                 const textY = y + height / 2 + 1.5;
    //                 doc.text(displayText, textX, textY);

    //                 return height;
    //             }
    //         };

    //         // Draw initial header
    //         addPageHeader();

    //         // === Draw Header Row ===
    //         let currentX = startX;
    //         let headerRowHeight = defaultRowHeight;

    //         const headerHeights = headers.map((header, i) => {
    //             const heightUsed = drawCell(currentX, startY, colWidths[i], defaultRowHeight, header, colors.headerBg, colors.headerText, true, false, true);
    //             currentX += colWidths[i];
    //             return heightUsed;
    //         });
    //         headerRowHeight = Math.max(...headerHeights);
    //         startY += headerRowHeight;

    //         // === Draw Data Rows ===
    //         allLines.forEach((line) => {
    //             if (startY + defaultRowHeight > pageHeight - 20) {
    //                 doc.addPage();
    //                 startY = 30;
    //                 addPageHeader();

    //                 currentX = startX;
    //                 headers.forEach((header, i) => {
    //                     drawCell(currentX, startY, colWidths[i], defaultRowHeight, header, colors.headerBg, colors.headerText, true, false, true);
    //                     currentX += colWidths[i];
    //                 });
    //                 startY += headerRowHeight;
    //             }

    //             const rowData = [
    //                 line.productName || '',
    //                 line.locationName || '',
    //                 line.SBQQ__StartDate__c || '',
    //                 line.SBQQ__EffectiveSubscriptionTerm__c || '',
    //                 line.SBQQ__EndDate__c || '',
    //                 line.AP_Density__c || '',
    //                 line.SBQQ__Quantity__c || '',
    //                 line.SBQQ__SubscriptionType__c || '',
    //                 line.SBQQ__Discount__c || '',
    //                 formatCurrency(line.ACV_Price__c), // Format ACV
    //                 formatCurrency(line.TCV_Price__c)  // Format TCV
    //             ];

    //             const acvValue = line.ACV_Price__c;
    //             const tcvValue = line.TCV_Price__c;
    //             const isQuoteLine = (acvValue !== '' && acvValue != null && acvValue > 0) || (tcvValue !== '' && tcvValue != null && tcvValue > 0);
    //             //console.log(line.hasChildren);
    //             //const isQuoteLine = line.hasChildren ? true : false;
    //             const rowBgColor = isQuoteLine ? colors.quoteLine : colors.lineItem;

    //             currentX = startX;
    //             let maxRowHeight = defaultRowHeight;
    //             const rowHeights = [];

    //             rowData.forEach((cellValue, colIndex) => {
    //                 let textColor = colors.black;
    //                 let useBadge = false;
    //                 let badgeBg = colors.black;
    //                 let badgeText = '';

    //                 // Determine if we need a badge and its properties
    //                 if (colIndex === 3 && cellValue) { // Sub Term
    //                     useBadge = true;
    //                     badgeBg = colors.termBadgeBg;
    //                     textColor = colors.subTerm;
    //                     badgeText = String(cellValue);
    //                 } else if (colIndex === 6 && cellValue) { // Qty
    //                     useBadge = true;
    //                     badgeBg = colors.qtyBadgeBg;
    //                     textColor = [55, 65, 81]; // gray-700
    //                     badgeText = String(cellValue);
    //                 } else if (colIndex === 7 && cellValue) { // Type
    //                     useBadge = true;
    //                     const typeValue = (cellValue || '').toLowerCase();
    //                     if (typeValue === 'renewable') {
    //                         badgeBg = colors.renewableBadgeBg;
    //                         textColor = colors.renewable;
    //                     } else if (typeValue === 'one-time') {
    //                         badgeBg = colors.onetimeBadgeBg;
    //                         textColor = colors.oneTime;
    //                     }
    //                     badgeText = String(cellValue).toUpperCase();
    //                 } else if (colIndex === 8 && cellValue) { // Disc %
    //                     useBadge = true;
    //                     badgeBg = colors.discountBadgeBg;
    //                     textColor = colors.discount;
    //                     // Format with 2 decimal places and add %
    //                     const discValue = parseFloat(cellValue);
    //                     badgeText = isNaN(discValue) ? '0.00%' : discValue.toFixed(2) + '%';
    //                 } else {
    //                     // Regular cell colors
    //                     switch (colIndex) {
    //                         case 1: textColor = colors.location; break;
    //                         case 9: textColor = colors.acv; break;
    //                         case 10: textColor = colors.tcv; break;
    //                     }
    //                 }

    //                 // Draw the cell background first
    //                 doc.setFillColor(...rowBgColor);
    //                 doc.rect(currentX, startY, colWidths[colIndex], defaultRowHeight, 'F');

    //                 if (useBadge) {
    //                     // Draw badge
    //                     drawBadge(currentX, startY, colWidths[colIndex], defaultRowHeight, badgeText, badgeBg, textColor, false);
    //                     rowHeights.push(defaultRowHeight);
    //                 } else {
    //                     // Draw regular cell content
    //                     const isProductNameCol = colIndex === 0;
    //                     const locationWrap = colIndex === 1;
    //                     const isCurrencyCol = colIndex === 9 || colIndex === 10; // ACV or TCV columns
    //                     const cellHeight = drawCell(currentX, startY, colWidths[colIndex], defaultRowHeight,
    //                         String(cellValue), rowBgColor, textColor, false, isProductNameCol, locationWrap, isCurrencyCol);
    //                     rowHeights.push(cellHeight);
    //                 }

    //                 currentX += colWidths[colIndex];
    //             });

    //             maxRowHeight = Math.max(...rowHeights);
    //             startY += maxRowHeight;
    //         });

    //         // === Add Subtotal Row ===
    //         // Add space before subtotal
    //         startY += 4;
    //         if (startY + 10 > pageHeight - 20) {
    //             doc.addPage();
    //             startY = 30;
    //             addPageHeader();
    //         }

    //         currentX = startX;

    //         // Calculate position for subtotal box (spans last 3 columns)
    //         for (let i = 0; i < headers.length - 3; i++) {
    //             currentX += colWidths[i];
    //         }

    //         const mergedWidth = colWidths[headers.length - 3] + colWidths[headers.length - 2] + colWidths[headers.length - 1];
    //         const subtotalHeight = 9; // Slightly taller for emphasis
    //         const cornerRadius = 2;

    //         // Draw rounded rectangle for subtotal
    //         doc.setFillColor(...colors.subtotalBg);
    //         roundedRect(currentX, startY, mergedWidth, subtotalHeight, cornerRadius);

    //         // Draw subtotal text (larger font)
    //         doc.setFont('helvetica', 'bold');
    //         doc.setFontSize(10); // Larger font size
    //         doc.setTextColor(255, 255, 255);
    //         const subtotalText = 'Subtotal: ' + this.formattedSubtotal;
    //         const textWidth = doc.getTextWidth(subtotalText);
    //         const textX = currentX + (mergedWidth - textWidth) / 2;
    //         const textY = startY + subtotalHeight / 2 + 2;
    //         doc.text(subtotalText, textX, textY);

    //         startY += subtotalHeight;

    //         // Add page numbers
    //         const pageCount = doc.internal.getNumberOfPages();
    //         for (let i = 1; i <= pageCount; i++) {
    //             doc.setPage(i);
    //             doc.setFontSize(8);
    //             doc.setTextColor(0, 0, 0);
    //             doc.text(`Page ${i} of ${pageCount}`, 105, pageHeight - 10, { align: 'center' });
    //         }

    //         // === Save PDF ===
    //         let quoteNumber = '';
    //         if (this.quoteName) {
    //             const match = this.quoteName.match(/Q-(\d+)/i);
    //             if (match && match[1]) quoteNumber = match[1];
    //         }
    //         const fileName = `Quote_${quoteNumber || (this.quoteName ? this.quoteName.replace(/\s+/g, '_') : 'Export')}.pdf`;
    //         doc.save(fileName);

    //         this.showToast('Success', 'Quote Lines exported to PDF successfully.', 'success');

    //     } catch (error) {
    //         console.error('Error exporting PDF:', error);
    //         this.showToast('Error', 'Something went wrong while exporting PDF.', 'error');
    //     }
    // }

    async handleExportPdf(event, forEmail = false) {
        if (event) {
            try {
                event.preventDefault();
                event.stopPropagation();
            } catch (e) {
                // ignore
            }
        }

        try {
            const { jsPDF } = window.jspdf;

            const doc = new jsPDF({
                orientation: 'portrait',
                unit: 'mm',
                format: 'a4'
            });

            // Use buildDisplayList logic to respect includeZeroQuantity filter
            const displayList = [];

            this.parentLines.forEach(parent => {
                // Skip parent if parent itself has zero quantity and checkbox is unchecked
                if (!this.includeZeroQuantity && (!parent.SBQQ__Quantity__c || parent.SBQQ__Quantity__c === 0)) {
                    return;
                }

                // Add parent with proper formatting
                const parentCopy = { ...parent };
                parentCopy.rowClass = parent.hasChildren ? 'parent-row has-children' : 'parent-row';
                parentCopy.productClass = 'product-cell parent-product';
                parentCopy.typeClass = this.getTypeClass(parent.SBQQ__SubscriptionType__c);
                displayList.push(parentCopy);

                // Add children based on includeZeroQuantity filter
                if (this.childLinesMap.has(parent.Id)) {
                    const children = this.childLinesMap.get(parent.Id);

                    // Separate children by quantity (non-zero first, then zero)
                    const nonZeroChildren = children.filter(child =>
                        child.SBQQ__Quantity__c && child.SBQQ__Quantity__c > 0
                    );
                    const zeroChildren = children.filter(child =>
                        !child.SBQQ__Quantity__c || child.SBQQ__Quantity__c === 0
                    );

                    // First add non-zero quantity children
                    nonZeroChildren.forEach(child => {
                        const childCopy = { ...child };
                        childCopy.level = 1;
                        childCopy.displayNumber = '';
                        childCopy.rowClass = 'child-row';
                        childCopy.productClass = 'product-cell child-product';
                        childCopy.typeClass = this.getTypeClass(child.SBQQ__SubscriptionType__c);
                        displayList.push(childCopy);
                    });

                    // Then add zero quantity children (only if includeZeroQuantity is true)
                    if (this.includeZeroQuantity) {
                        zeroChildren.forEach(child => {
                            const childCopy = { ...child };
                            childCopy.level = 1;
                            childCopy.displayNumber = '';
                            childCopy.rowClass = 'child-row';
                            childCopy.productClass = 'product-cell child-product';
                            childCopy.typeClass = this.getTypeClass(child.SBQQ__SubscriptionType__c);
                            displayList.push(childCopy);
                        });
                    }
                }
            });

            const allLines = displayList;

            if (!allLines || allLines.length === 0) {
                if (!forEmail) this.showToast('No Data', 'There are no quote lines to export.', 'warning');
                return null;
            }

            // === Helper function to format currency ===
            const formatCurrency = (value) => {
                if (value === null || value === undefined || value === '') {
                    return '';
                }
                const numValue = parseFloat(value);
                if (isNaN(numValue)) {
                    return '';
                }
                return '$' + numValue.toLocaleString('en-US', {
                    minimumFractionDigits: 2,
                    maximumFractionDigits: 2
                });
            };

            // === Define headers ===
            const headers = [
                'Product Name',
                'Location',
                'Start Date',
                'Sub Term',
                'End Date',
                'AP Density',
                'Qty',
                'Type',
                'Disc %',
                'ACV',
                'TCV'
            ];

            // === Column widths for A4 portrait ===
            const colWidths = [28, 18, 19, 10, 19, 11, 11, 16, 11, 23, 23];
            const startX = 10;
            let startY = 30;
            const defaultRowHeight = 7;
            const pageHeight = 297;

            // === Color definitions (RGB) ===
            const colors = {
                headerBg: [1, 118, 211],
                headerText: [255, 255, 255],
                location: [30, 64, 175],
                subTerm: [55, 48, 163],
                renewable: [6, 95, 70],
                oneTime: [159, 18, 57],
                discount: [220, 38, 38],
                acv: [5, 150, 105],
                tcv: [255, 0, 146],
                quoteLine: [255, 249, 219],
                lineItem: [239, 246, 255],
                black: [0, 0, 0],
                border: [0, 0, 0],
                subtotalBg: [4, 120, 87],
                termBadgeBg: [224, 231, 255],
                qtyBadgeBg: [243, 244, 246],
                discountBadgeBg: [254, 243, 199],
                renewableBadgeBg: [209, 250, 229],
                onetimeBadgeBg: [252, 231, 243]
            };

            // Helper function for rounded rectangle
            const roundedRect = (x, y, width, height, radius) => {
                doc.roundedRect(x, y, width, height, radius, radius, 'F');
            };

            // Helper function to add page header
            const addPageHeader = () => {
                doc.setFontSize(16);
                doc.setFont('helvetica', 'bold');
                doc.text('Quote Lines Export', startX, 15);
                doc.setFontSize(9);
                doc.setFont('helvetica', 'normal');
                doc.text(`Generated: ${new Date().toLocaleDateString('en-US')}`, startX, 22);
            };

            // Helper function to split text
            const splitText = (text, maxWidth) => {
                doc.setFontSize(7);
                const lines = doc.splitTextToSize(text, maxWidth - 2);
                return lines;
            };

            // Helper function to draw badge
            const drawBadge = (x, y, width, height, text, bgColor, textColor, isBold = false) => {
                doc.setFont('helvetica', isBold ? 'bold' : 'normal');
                doc.setFontSize(6.5);

                const textWidth = doc.getTextWidth(text);
                const minBadgeWidth = 8;
                const calculatedWidth = textWidth + 4;
                const badgeWidth = Math.max(minBadgeWidth, Math.min(width - 2, calculatedWidth));

                const badgeHeight = height - 2;
                const badgeX = x + (width - badgeWidth) / 2;
                const badgeY = y + 1;
                const radius = 1.5;

                doc.setFillColor(...bgColor);
                roundedRect(badgeX, badgeY, badgeWidth, badgeHeight, radius);

                doc.setTextColor(...textColor);
                const textX = badgeX + (badgeWidth - textWidth) / 2;
                const textY = badgeY + badgeHeight / 2 + 1.2;
                doc.text(text, textX, textY);
            };

            // Helper function to draw cell
            const drawCell = (x, y, width, height, text, bgColor, textColor, isBold = false, isProductName = false, wrapText = false, isCurrency = false) => {
                doc.setFillColor(...bgColor);
                doc.rect(x, y, width, height, 'F');

                doc.setTextColor(...textColor);
                doc.setFont('helvetica', isBold ? 'bold' : 'normal');
                doc.setFontSize(isCurrency ? 6 : 7);

                if ((isProductName || wrapText) && text.length > 0) {
                    const lines = splitText(text, width);
                    const lineHeight = 2.5;
                    const startTextY = y + (height - (lines.length * lineHeight)) / 2 + 2;

                    lines.forEach((line, index) => {
                        const textWidth = doc.getTextWidth(line);
                        const textX = x + (width - textWidth) / 2;
                        const textY = startTextY + (index * lineHeight);
                        doc.text(line, textX, textY);
                    });

                    return lines.length * 2.5 + 2;
                } else {
                    const maxChars = Math.floor(width / 1.8);
                    const displayText = text.length > maxChars ? text.substring(0, maxChars - 2) + '..' : text;

                    const textWidth = doc.getTextWidth(displayText);
                    const textX = x + (width - textWidth) / 2;
                    const textY = y + height / 2 + 1.5;
                    doc.text(displayText, textX, textY);

                    return height;
                }
            };

            // Draw initial header
            addPageHeader();

            // === Draw Header Row ===
            let currentX = startX;
            let headerRowHeight = defaultRowHeight;

            const headerHeights = headers.map((header, i) => {
                const heightUsed = drawCell(currentX, startY, colWidths[i], defaultRowHeight, header, colors.headerBg, colors.headerText, true, false, true);
                currentX += colWidths[i];
                return heightUsed;
            });
            headerRowHeight = Math.max(...headerHeights);
            startY += headerRowHeight;

            // === Draw Data Rows ===
            allLines.forEach((line) => {
                if (startY + defaultRowHeight > pageHeight - 20) {
                    doc.addPage();
                    startY = 30;
                    addPageHeader();

                    currentX = startX;
                    headers.forEach((header, i) => {
                        drawCell(currentX, startY, colWidths[i], defaultRowHeight, header, colors.headerBg, colors.headerText, true, false, true);
                        currentX += colWidths[i];
                    });
                    startY += headerRowHeight;
                }

                const rowData = [
                    line.productName || '',
                    line.locationName || '',
                    line.SBQQ__StartDate__c || '',
                    line.SBQQ__EffectiveSubscriptionTerm__c || '',
                    line.SBQQ__EndDate__c || '',
                    line.AP_Density__c || '',
                    line.SBQQ__Quantity__c || '',
                    line.SBQQ__SubscriptionType__c || '',
                    line.SBQQ__Discount__c || '',
                    formatCurrency(line.ACV_Price__c),
                    formatCurrency(line.TCV_Price__c)
                ];

                const acvValue = line.ACV_Price__c;
                const tcvValue = line.TCV_Price__c;
                const isQuoteLine = (acvValue !== '' && acvValue != null && acvValue > 0) || (tcvValue !== '' && tcvValue != null && tcvValue > 0);
                const rowBgColor = isQuoteLine ? colors.quoteLine : colors.lineItem;

                currentX = startX;
                let maxRowHeight = defaultRowHeight;
                const rowHeights = [];

                rowData.forEach((cellValue, colIndex) => {
                    let textColor = colors.black;
                    let useBadge = false;
                    let badgeBg = colors.black;
                    let badgeText = '';

                    if (colIndex === 3 && cellValue) {
                        useBadge = true;
                        badgeBg = colors.termBadgeBg;
                        textColor = colors.subTerm;
                        badgeText = String(cellValue);
                    } else if (colIndex === 6 && cellValue) {
                        useBadge = true;
                        badgeBg = colors.qtyBadgeBg;
                        textColor = [55, 65, 81];
                        badgeText = String(cellValue);
                    } else if (colIndex === 7 && cellValue) {
                        useBadge = true;
                        const typeValue = (cellValue || '').toLowerCase();
                        if (typeValue === 'renewable') {
                            badgeBg = colors.renewableBadgeBg;
                            textColor = colors.renewable;
                        } else if (typeValue === 'one-time') {
                            badgeBg = colors.onetimeBadgeBg;
                            textColor = colors.oneTime;
                        }
                        badgeText = String(cellValue).toUpperCase();
                    } else if (colIndex === 8 && cellValue) {
                        useBadge = true;
                        badgeBg = colors.discountBadgeBg;
                        textColor = colors.discount;
                        const discValue = parseFloat(cellValue);
                        badgeText = isNaN(discValue) ? '0.00%' : discValue.toFixed(2) + '%';
                    } else {
                        switch (colIndex) {
                            case 1: textColor = colors.location; break;
                            case 9: textColor = colors.acv; break;
                            case 10: textColor = colors.tcv; break;
                        }
                    }

                    doc.setFillColor(...rowBgColor);
                    doc.rect(currentX, startY, colWidths[colIndex], defaultRowHeight, 'F');

                    if (useBadge) {
                        drawBadge(currentX, startY, colWidths[colIndex], defaultRowHeight, badgeText, badgeBg, textColor, false);
                        rowHeights.push(defaultRowHeight);
                    } else {
                        const isProductNameCol = colIndex === 0;
                        const locationWrap = colIndex === 1;
                        const isCurrencyCol = colIndex === 9 || colIndex === 10;
                        const cellHeight = drawCell(currentX, startY, colWidths[colIndex], defaultRowHeight,
                            String(cellValue), rowBgColor, textColor, false, isProductNameCol, locationWrap, isCurrencyCol);
                        rowHeights.push(cellHeight);
                    }

                    currentX += colWidths[colIndex];
                });

                maxRowHeight = Math.max(...rowHeights);
                startY += maxRowHeight;
            });

            // === Add Subtotal Row ===
            startY += 4;
            if (startY + 10 > pageHeight - 20) {
                doc.addPage();
                startY = 30;
                addPageHeader();
            }

            currentX = startX;

            for (let i = 0; i < headers.length - 3; i++) {
                currentX += colWidths[i];
            }

            const mergedWidth = colWidths[headers.length - 3] + colWidths[headers.length - 2] + colWidths[headers.length - 1];
            const subtotalHeight = 9;
            const cornerRadius = 2;

            doc.setFillColor(...colors.subtotalBg);
            roundedRect(currentX, startY, mergedWidth, subtotalHeight, cornerRadius);

            doc.setFont('helvetica', 'bold');
            doc.setFontSize(10);
            doc.setTextColor(255, 255, 255);
            const subtotalText = 'Subtotal: ' + this.formattedSubtotal;
            const textWidth = doc.getTextWidth(subtotalText);
            const textX = currentX + (mergedWidth - textWidth) / 2;
            const textY = startY + subtotalHeight / 2 + 2;
            doc.text(subtotalText, textX, textY);

            startY += subtotalHeight;

            // Add page numbers
            const pageCount = doc.internal.getNumberOfPages();
            for (let i = 1; i <= pageCount; i++) {
                doc.setPage(i);
                doc.setFontSize(8);
                doc.setTextColor(0, 0, 0);
                doc.text(`Page ${i} of ${pageCount}`, 105, pageHeight - 10, { align: 'center' });
            }

            // === Generate filename ===
            let quoteNumber = '';
            if (this.quoteName) {
                const match = this.quoteName.match(/Q-(\d+)/i);
                if (match && match[1]) quoteNumber = match[1];
            }
            const fileName = `Quote_${quoteNumber || (this.quoteName ? this.quoteName.replace(/\s+/g, '_') : 'Export')}.pdf`;

            if (forEmail) {
                // Return base64 for email
                const pdfBase64 = doc.output('datauristring').split(',')[1];
                return { base64: pdfBase64, fileName };
            }

            // === Save PDF for normal download ===
            doc.save(fileName);
            this.showToast('Success', 'Quote Lines exported to PDF successfully.', 'success');
            return { base64: doc.output('datauristring').split(',')[1], fileName };

        } catch (error) {
            console.error('Error exporting PDF:', error);
            if (!forEmail) this.showToast('Error', 'Something went wrong while exporting PDF.', 'error');
            return null;
        }
    }

    // Minimal helper to generate base64 Excel and filename (re-uses code from handleExportExcel)
    generateExcelBase64() {
        try {
            const XLSX = window.XLSX;
            const allLines = this.allQuoteLines;
            if (!allLines || allLines.length === 0) {
                this.showToast('No Data', 'There are no quote lines to export.', 'warning');
                return null;
            }

            const headers = [
                'Product Name', 'Location', 'Start Date', 'Sub Term', 'End Date', 'AP Density', 'Qty', 'Type', 'Disc %', 'ACV', 'TCV'
            ];

            const data = [headers];
            allLines.forEach(line => {
                const row = [
                    line.productName || '',
                    line.locationName || '',
                    line.SBQQ__StartDate__c || '',
                    line.SBQQ__EffectiveSubscriptionTerm__c || '',
                    line.SBQQ__EndDate__c || '',
                    line.AP_Density__c || '',
                    line.SBQQ__Quantity__c || '',
                    line.SBQQ__SubscriptionType__c || '',
                    line.SBQQ__Discount__c || '',
                    line.ACV_Price__c || '',
                    line.TCV_Price__c || ''
                ];
                data.push(row);
            });

            const subtotalRow = new Array(headers.length).fill('');
            subtotalRow[10] = 'Subtotal: ' + this.formattedSubtotal;
            data.push(subtotalRow);

            const worksheet = XLSX.utils.aoa_to_sheet(data);
            const workbook = XLSX.utils.book_new();
            let quoteNumber = '';
            if (this.quoteName) {
                const match = this.quoteName.match(/Q-(\d+)/i);
                if (match && match[1]) quoteNumber = match[1];
            }
            const sheetName = `QuoteLines-${quoteNumber}`.substring(0, 31);
            XLSX.utils.book_append_sheet(workbook, worksheet, sheetName);

            const wbout = XLSX.write(workbook, { bookType: 'xlsx', type: 'base64' });
            const fileName = quoteNumber ? `Quote_${quoteNumber}.xlsx` : `Quote_Export.xlsx`;

            return { base64: wbout, fileName };
        } catch (err) {
            console.error('generateExcelBase64 error', err);
            this.showToast('Error', 'Unable to create Excel for email.', 'error');
            return null;
        }
    }

    async openEmailModal() {
        const excelRes = await this.handleExportExcel(null, true);
        if (!excelRes || !excelRes.base64) {
            this.showToast('Error', 'Unable to generate Excel for email.', 'error');
            return;
        }
        this.excelBase64 = excelRes.base64;
        this.excelFileName = excelRes.fileName;

        try {
            const resp = await getUsersForLookup();
            console.log('getUsersForLookup response:', resp);

            // ✅ Always expect resp to be an object with users, body, subject
            const users = Array.isArray(resp?.users) ? resp.users : [];

            // ✅ Map users to dropdown options
            this.allUserOptions = users.map(u => ({
                label: `${u.Name || ''}${u.Email ? ' <' + u.Email + '>' : ''}`,
                value: u.Id,
                rawName: u.Name,
                rawEmail: u.Email
            }));

            // ✅ Set email defaults
            this.emailSubject = resp.subject || '';
            this.emailBody = resp.body || '';
            this.canSendEmail = resp.canSendEmail;

            // ✅ Open modal after data is ready
            this.isEmailModalOpen = true;

            console.log('✅ Loaded users:', this.allUserOptions.length);
        } catch (err) {
            console.error('openEmailModal error', err);
            this.showToast('Error', 'Failed to load users for email.', 'error');
        }
    }

    async userhasAccesstoSendEmail() {

        try {
            const resp = await getUsersForLookup();
            this.canSendEmail = resp.canSendEmail;

        } catch (err) {
            console.error('error', err);
        }
    }

    async userhasAccesstoSendPDFEmail() {

        try {
            const resp = await getPdfUsersForLookup();
            this.canSendPDFEmail = resp.canSendEmail;

        } catch (err) {
            console.error('error', err);
        }
    }


    closeEmailModal() {
        this.isEmailModalOpen = false;
        this.selectedUsers = [];  // CHANGED
        this.userSearchTerm = '';
        this.isUserSearchOpen = false;
        this.isSending = false;
    }

    handleUserSearch(event) {
        this.userSearchTerm = event.target.value.toLowerCase();
        if (this.userSearchTerm.length > 0) {
            this.filteredUserOptions = this.allUserOptions.filter(u =>
                u.label.toLowerCase().includes(this.userSearchTerm) &&
                !this.selectedUsers.some(su => su.Id === u.value)
            );
            this.showResults = this.filteredUserOptions.length > 0;
        } else {
            this.showResults = false;
        }
    }

    handleUserSearchFocus() {
        this.filteredUserOptions = this.allUserOptions.filter(user => {
            return !this.selectedUsers.some(su => su.Id === user.value);
        });
        this.isUserSearchOpen = true;
    }

    handleSelectUser(event) {
        const userId = event.currentTarget.dataset.id;
        const user = this.allUserOptions.find(u => u.value === userId);
        if (user) {
            this.selectedUsers = [
                ...this.selectedUsers,
                {
                    Id: user.value,
                    displayLabel: user.label,
                    Email: user.rawEmail
                }
            ];
        }
        this.userSearchTerm = '';
        this.showResults = false;
    }

    handleRemoveUser(event) {
        const userIdToRemove = event.detail.name;
        this.selectedUsers = this.selectedUsers.filter(user => user.Id !== userIdToRemove);
    }

    async handleSendEmail() {
        // CHANGED validation:
        if (!this.selectedUsers || this.selectedUsers.length === 0) {
            this.showToast('Validation', 'Please select at least one recipient.', 'warning');
            return;
        }
        if (!this.emailBody || !this.emailSubject) {
            this.showToast('Validation', 'Please complete all required fields before sending.', 'warning');
            return;
        }
        if (!this.excelBase64 || !this.excelFileName) {
            this.showToast('Error', 'Attachment not available.', 'error');
            return;
        }
        this.isLoading = true;
        this.isSending = true;
        try {
            // CHANGED: Send array of user IDs
            await sendQuoteEmail({
                quoteId: this.recordId,
                toUserIds: this.selectedUsers.map(u => u.Id),  // CHANGED
                base64File: this.excelBase64,
                fileName: this.excelFileName,
                subject: this.emailSubject,
                body: this.emailBody
            });
            this.showToast('Success', 'Email sent successfully to ' + this.selectedUsers.length + ' recipient(s).', 'success');
            this.closeEmailModal();
            this.isLoading = false;
        } catch (err) {
            console.error('sendQuoteEmail error', err);
            this.showToast('Error', 'Failed to send email. ' + (err?.body?.message || ''), 'error');
            this.isSending = false;
            this.isLoading = false;
        }
    }

    handleSubjectChange(event) {
        this.emailSubject = event.target.value;
        console.log(this.emailSubject);
    }

    handleBodyChange(event) {
        this.emailBody = event.target.value;
        console.log(this.emailBody);
    }

    // Check if sforce.one API is available
    checkSforceOneAvailability() {
        this.hasSforceOne = typeof sforce !== 'undefined'
            && sforce.one
            && typeof sforce.one.showToast === 'function';

        console.log('sforce.one available:', this.hasSforceOne);
    }

    // Custom notification fallback
    showCustomNotification(title, message, variant) {
        const id = Date.now();
        const notification = {
            id: id,
            title: title,
            message: message,
            variant: variant,
            icon: this.getNotificationIcon(variant),
            cssClass: `notification notification-${variant} slide-in`
        };

        this.notifications = [...this.notifications, notification];

        // Auto-remove after 5 seconds
        setTimeout(() => {
            this.removeNotification(id);
        }, 5000);
    }

    removeNotification(id) {
        this.notifications = this.notifications.map(notif =>
            notif.id === id ? { ...notif, cssClass: notif.cssClass + ' fade-out' } : notif
        );

        setTimeout(() => {
            this.notifications = this.notifications.filter(notif => notif.id !== id);
        }, 300);
    }

    handleCloseNotification(event) {
        const notifId = parseInt(event.currentTarget.dataset.id);
        this.removeNotification(notifId);
    }

    getNotificationIcon(variant) {
        const iconMap = {
            'success': 'utility:success',
            'error': 'utility:error',
            'warning': 'utility:warning',
            'info': 'utility:info'
        };
        return iconMap[variant] || 'utility:info';
    }



    async openPdfEmailModal() {
        const pdfRes = await this.handleExportPdf(null, true);
        if (!pdfRes || !pdfRes.base64) {
            this.showToast('Error', 'Unable to generate PDF for email.', 'error');
            return;
        }
        this.pdfBase64 = pdfRes.base64;
        this.pdfFileName = pdfRes.fileName;

        try {
            const resp = await getPdfUsersForLookup();
            console.log('getPdfUsersForLookup response:', resp);

            const users = Array.isArray(resp?.users) ? resp.users : [];

            this.allPdfUserOptions = users.map(u => ({
                label: `${u.Name || ''}${u.Email ? ' <' + u.Email + '>' : ''}`,
                value: u.Id,
                rawName: u.Name,
                rawEmail: u.Email
            }));

            this.pdfEmailSubject = resp.subject || '';
            this.pdfEmailBody = resp.body || '';

            this.isPdfEmailModalOpen = true;

            console.log('✅ Loaded users for PDF email:', this.allPdfUserOptions.length);
        } catch (err) {
            console.error('openPdfEmailModal error', err);
            this.showToast('Error', 'Failed to load users for PDF email.', 'error');
        }
    }

    closePdfEmailModal() {
        this.isPdfEmailModalOpen = false;
        this.selectedPdfUsers = [];
        this.pdfUserSearchTerm = '';
        this.showPdfResults = false;
        this.isPdfSending = false;
    }

    handlePdfUserSearch(event) {
        this.pdfUserSearchTerm = event.target.value.toLowerCase();
        if (this.pdfUserSearchTerm.length > 0) {
            this.filteredPdfUserOptions = this.allPdfUserOptions.filter(u =>
                u.label.toLowerCase().includes(this.pdfUserSearchTerm) &&
                !this.selectedPdfUsers.some(su => su.Id === u.value)
            );
            this.showPdfResults = this.filteredPdfUserOptions.length > 0;
        } else {
            this.showPdfResults = false;
        }
    }

    handleSelectPdfUser(event) {
        const userId = event.currentTarget.dataset.id;
        const user = this.allPdfUserOptions.find(u => u.value === userId);
        if (user) {
            this.selectedPdfUsers = [
                ...this.selectedPdfUsers,
                {
                    Id: user.value,
                    displayLabel: user.label,
                    Email: user.rawEmail
                }
            ];
        }
        this.pdfUserSearchTerm = '';
        this.showPdfResults = false;
    }

    handleRemovePdfUser(event) {
        const userIdToRemove = event.detail.name;
        this.selectedPdfUsers = this.selectedPdfUsers.filter(user => user.Id !== userIdToRemove);
    }

    async handleSendPdfEmail() {
        if (!this.selectedPdfUsers || this.selectedPdfUsers.length === 0) {
            this.showToast('Validation', 'Please select at least one recipient.', 'warning');
            return;
        }
        if (!this.pdfEmailBody || !this.pdfEmailSubject) {
            this.showToast('Validation', 'Please complete all required fields before sending.', 'warning');
            return;
        }
        if (!this.pdfBase64 || !this.pdfFileName) {
            this.showToast('Error', 'PDF attachment not available.', 'error');
            return;
        }

        this.isLoading = true;
        this.isPdfSending = true;

        try {
            await sendPdfQuoteEmail({
                quoteId: this.recordId,
                toUserIds: this.selectedPdfUsers.map(u => u.Id),
                base64File: this.pdfBase64,
                fileName: this.pdfFileName,
                subject: this.pdfEmailSubject,
                body: this.pdfEmailBody
            });
            this.showToast('Success', 'PDF email sent successfully to ' + this.selectedPdfUsers.length + ' recipient(s).', 'success');
            this.closePdfEmailModal();
            this.isLoading = false;
        } catch (err) {
            console.error('sendPdfEmail error', err);
            this.showToast('Error', 'Failed to send PDF email. ' + (err?.body?.message || ''), 'error');
            this.isPdfSending = false;
            this.isLoading = false;
        }
    }

    handlePdfSubjectChange(event) {
        this.pdfEmailSubject = event.target.value;
    }

    handlePdfBodyChange(event) {
        this.pdfEmailBody = event.target.value;
    }
}