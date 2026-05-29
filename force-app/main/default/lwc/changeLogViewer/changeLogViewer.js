import { LightningElement, api, track, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getChangeLogData from '@salesforce/apex/ChangeLogController.getChangeLogData';

export default class ChangeLogDisplay extends LightningElement {
    @api recordId;
    @track changeLogData = [];
    @track filteredData = [];
    @track displayedData = [];
    @track isLoading = false;
    @track error;
    @track hasData = false;
    @track showTableData = false;
    
    // Pagination properties
    @track currentPage = 1;
    @track pageSize = 15;
    @track totalRecords = 0;
    @track showAllRecords = false;
    
    // Search properties
    @track searchTerm = '';
    
    // Sorting properties
    @track sortDirection = 'desc';
    @track sortedBy = 'modifiedDateTime';

    // Table columns configuration
    columns = [
        {
            label: 'Modified Field',
            fieldName: 'modifiedField',
            type: 'text',
            sortable: true,
            cellAttributes: {
                class: 'slds-text-color_default'
            }
        },
        {
            label: 'Old Value',
            fieldName: 'oldValue',
            type: 'text',
            sortable: true,
            cellAttributes: {
                class: 'slds-text-color_default'
            }
        },
        {
            label: 'New Value',
            fieldName: 'newValue',
            type: 'text',
            sortable: true,
            cellAttributes: {
                class: 'slds-text-color_default'
            }
        },
        {
            label: 'Modified On',
            fieldName: 'modifiedDateTime',
            type: 'text',
            sortable: true,
            cellAttributes: {
                class: 'slds-text-color_default'
            }
        },
        {
            label: 'Modified By',
            fieldName: 'modifiedByUrl',
            type: 'url',
            typeAttributes: {
                label: { fieldName: 'modifiedByName' },
                tooltip: 'View User',
                target: '_blank'
            },
            cellAttributes: {
                class: 'slds-text-link'
            },
            sortable: true
        },
        {
            label: 'Data Type',
            fieldName: 'dataType',
            type: 'text',
            sortable: true,
            cellAttributes: {
                class: 'slds-text-color_default'
            }
        }
    ];

    handleLoadChangeLogData() {
        this.isLoading = true;
        // Reset toggle and pagination when loading data
        this.showAllRecords = false;
        this.currentPage = 1;
        refreshApex(this.wiredChangeLogResult).finally(() => {
            this.isLoading = false;
            this.showTableData = true;
        });
    }

    wiredChangeLogResult; // To hold the wired result for refresh
    @wire(getChangeLogData, { recordId: '$recordId' })
    wiredChangeLogData(result) {
        this.wiredChangeLogResult = result;
        this.isLoading = true;

        if (result.data) {
            if (result.data.length > 0) {
                this.processChangeLogData(result.data);
                this.hasData = true;
                this.applyFiltersAndPagination();
            } else {
                this.changeLogData = [];
                this.filteredData = [];
                this.displayedData = [];
                this.hasData = false;
                this.totalRecords = 0;
            }
            this.error = null;
        } else if (result.error) {
            this.error = result.error.body ? result.error.body.message : result.error.message;
            console.error('Error loading change log data:', result.error);
            this.hasData = false;
        }

        this.isLoading = false;
    }

    formatAMPM(dateTimeStr) {
        const date = new Date(dateTimeStr);
        return new Intl.DateTimeFormat('en-US', {
            year: 'numeric',
            month: '2-digit',
            day: '2-digit',
            hour: '2-digit',
            minute: '2-digit',
            hour12: true
        }).format(date);
    }

    processChangeLogData(jsonDataList) {
        let processedData = [];

        jsonDataList.forEach(jsonData => {
            try {
                const parsedData = JSON.parse(jsonData);

                if (parsedData.Updated) {
                    Object.keys(parsedData.Updated).forEach(fieldName => {
                        const fieldChanges = parsedData.Updated[fieldName];

                        fieldChanges.forEach(change => {
                            processedData.push({
                                id: `${change.parentId}_${fieldName}_${change.modifiedDateTime}`,
                                recordName: change.recordName || '',
                                modifiedField: change.fieldLabel,
                                oldValue: this.decodeValue(change.oldValue),
                                newValue: this.decodeValue(change.newValue),
                                modifiedDateTime: this.formatAMPM(change.modifiedDateTime),
                                modifiedById: change.modifiedById,
                                modifiedByName: change.modifiedByName || change.modifiedById,
                                modifiedByUrl: `/lightning/r/User/${change.modifiedById}/view`,
                                dataType: change.fieldDataType || 'Text',
                                parentId: change.parentId,
                                // Store original date for sorting
                                originalModifiedDateTime: change.modifiedDateTime
                            });
                        });
                    });
                }
            } catch (parseError) {
                console.error('Error parsing JSON data:', parseError);
            }
        });

        // Sort by modified date (newest first) by default - FIXED: Don't sort here, let applyFiltersAndPagination handle it
        this.changeLogData = processedData;
    }

    decodeValue(encodedValue) {
        if (!encodedValue) return '';
        try {
            return decodeURIComponent(encodedValue.replace(/\+/g, ' '));
        } catch (error) {
            console.error('Error decoding value:', error);
            return encodedValue;
        }
    }

    // handleRefresh() {
    //     // Reset toggle and pagination when refreshing
    //     this.showAllRecords = false;
    //     this.currentPage = 1;
    //     this.handleLoadChangeLogData();
    // }

    // renderedCallback() {
    //     refreshApex(this.wiredChangeLogResult);
    // }

    // Search functionality
    handleSearch(event) {
        this.searchTerm = event.target.value;
        this.currentPage = 1; // Reset to first page when searching
        this.applyFiltersAndPagination();
    }

    // Show all toggle functionality
    handleShowAllToggle(event) {
        this.showAllRecords = event.target.checked;
        this.applyFiltersAndPagination();
    }

    // FIXED: Sorting functionality
    handleSort(event) {
        const { fieldName, sortDirection } = event.detail;
        this.sortedBy = fieldName;
        this.sortDirection = sortDirection;
        
        // Reset to first page when sorting
        this.currentPage = 1;
        
        // Apply filters and pagination which will handle sorting
        this.applyFiltersAndPagination();
    }

    // FIXED: Improved sorting logic
    sortData(data, fieldName, direction) {
        const sortedData = [...data]; // Create a copy to avoid mutating original
        
        sortedData.sort((a, b) => {
            let aVal = a[fieldName];
            let bVal = b[fieldName];
            
            // Handle date sorting specially
            if (fieldName === 'modifiedDateTime') {
                aVal = new Date(a.originalModifiedDateTime);
                bVal = new Date(b.originalModifiedDateTime);
            } else if (fieldName === 'modifiedByUrl') {
                // For user column, sort by name instead of URL
                aVal = a.modifiedByName;
                bVal = b.modifiedByName;
            }
            
            // Handle null/undefined values
            if (aVal == null && bVal == null) return 0;
            if (aVal == null) return direction === 'asc' ? -1 : 1;
            if (bVal == null) return direction === 'asc' ? 1 : -1;
            
            // Handle different data types
            if (aVal instanceof Date && bVal instanceof Date) {
                // Date comparison
                if (aVal < bVal) return direction === 'asc' ? -1 : 1;
                if (aVal > bVal) return direction === 'asc' ? 1 : -1;
                return 0;
            } else {
                // String comparison (case insensitive)
                const aStr = String(aVal).toLowerCase();
                const bStr = String(bVal).toLowerCase();
                
                if (aStr < bStr) return direction === 'asc' ? -1 : 1;
                if (aStr > bStr) return direction === 'asc' ? 1 : -1;
                return 0;
            }
        });
        
        return sortedData;
    }

    // FIXED: Apply filters and pagination
    applyFiltersAndPagination() {
        // Step 1: Apply search filter
        let workingData;
        if (this.searchTerm) {
            workingData = this.changeLogData.filter(record => 
                record.modifiedField.toLowerCase().includes(this.searchTerm.toLowerCase())
            );
        } else {
            workingData = [...this.changeLogData];
        }

        // Step 2: Apply sorting
        this.filteredData = this.sortData(workingData, this.sortedBy, this.sortDirection);
        
        this.totalRecords = this.filteredData.length;

        // Step 3: Apply pagination or show all
        if (this.showAllRecords) {
            this.displayedData = [...this.filteredData];
        } else {
            this.paginateData();
        }
    }

    // Pagination logic
    paginateData() {
        const startIndex = (this.currentPage - 1) * this.pageSize;
        const endIndex = startIndex + this.pageSize;
        this.displayedData = this.filteredData.slice(startIndex, endIndex);
    }

    // Pagination navigation
    handleNext() {
        if (!this.isLastPage) {
            this.currentPage++;
            this.paginateData();
        }
    }

    handlePrevious() {
        if (!this.isFirstPage) {
            this.currentPage--;
            this.paginateData();
        }
    }

    // Getters
    get showTable() {
        return this.hasData && !this.isLoading && !this.error;
    }

    get showNoData() {
        return !this.hasData && !this.isLoading && !this.error;
    }

    get showError() {
        return this.error && !this.isLoading;
    }

    get isSingleRecord() {
        return this.displayedData.length === 1;
    }

    get isTotalSingleRecord() {
        return this.totalRecords === 1;
    }

    get tableContainerClass() {
        return this.displayedData.length > 10 ? 'table-container-scrollable' : 'table-container-normal';
    }

    // Pagination getters
    get totalPages() {
        return Math.ceil(this.totalRecords / this.pageSize);
    }

    get isFirstPage() {
        return this.currentPage === 1;
    }

    get isLastPage() {
        return this.currentPage >= this.totalPages;
    }

    get showPagination() {
        return this.totalRecords > this.pageSize;
    }

    get startRecord() {
        return this.totalRecords === 0 ? 0 : (this.currentPage - 1) * this.pageSize + 1;
    }

    get endRecord() {
        const end = this.currentPage * this.pageSize;
        return end > this.totalRecords ? this.totalRecords : end;
    }
}