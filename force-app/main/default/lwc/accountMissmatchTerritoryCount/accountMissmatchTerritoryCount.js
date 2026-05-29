import { LightningElement, track, wire } from 'lwc';
import { getPicklistValues } from 'lightning/uiObjectInfoApi';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import ACCOUNT_OBJECT from '@salesforce/schema/Account';
import TYPE_FIELD from '@salesforce/schema/Account.Type';
import searchMismatchedAccounts from '@salesforce/apex/AccountStateCompareController.searchMismatchedAccounts';
import getJobStatus from '@salesforce/apex/AccountStateCompareController.getJobStatus';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import leadOwnersUpdate from '@salesforce/apex/AccountStateCompareController.updateAccountOwners';
import leadSAUpdate from '@salesforce/apex/AccountStateCompareController.updateAccountSA';
import leadADRsUpdate from '@salesforce/apex/AccountStateCompareController.updateAccountADR';
import leadAEsUpdate from '@salesforce/apex/AccountStateCompareController.updateAccountAE';

export default class AccountMissmatchTerritoryCount extends NavigationMixin(LightningElement) {
    @track billingCountry = '';
    @track showProcessingMessage = false;
    @track processingMessage = '';
    @track accountType = '';
    @track mismatchedMSPAccounts = [];
    @track mismatchedNonMSPAccounts = [];
    @track mismatchedJapanAccounts = [];
    @track isLoading = false;
    @track mismatchCount = 0;
    @track accountTypeOptions = [];
    @track stateSummary = [];
    @track territoryAssignments = [];
    @track startDate = '';
    @track endDate = '';
    @track sortByMSP;
    @track sortDirectionMSP;
    @track sortByNonMSP;
    @track sortDirectionNonMSP;
    @track sortByJapan;
    @track sortDirectionJapan;
    @track isActiveUsersOnly = false;

     @track selectedMSPRows = [];
    @track selectedMSPRowsDisplay = [];
    @track isBulkUpdateDisabled = true;

    @track selectedNonPRRowsDisplay = [];
    @track selectedRowsNonPR = [];
    @track isBulkUpdateDisabledNonPR = true;

    @track selectedJapanRowsDisplay = [];
    @track selectedRowsJapan = [];
    @track isBulkUpdateDisabledJapan = true;

    @track showConfirmPopup = false;
    @track popupMessage = '';
    @track selectedAE;
    @track selectedSA;
    @track selectedISR;
    @track selectedOwner;
    
    // Updated country options - only United States and Saudi Arabia
    countryOptions = [
        { label: 'United States', value: 'United States' },
        { label: 'Saudi Arabia', value: 'Saudi Arabia' },
        { label: 'Japan', value: 'Japan' }
    ];
    
    @track nonMSPColumns = [
        { 
            label: 'Name', 
            fieldName: 'NameUrl', 
            type: 'url', 
            typeAttributes: { 
                label: { fieldName: 'Name' }, 
                target: '_blank' 
            } 
        },
        { label: 'Billing State', fieldName: 'BillingState', type: 'text' },
        { 
            label: 'Current Owner', 
            fieldName: 'OwnerUrl', 
            type: 'url', 
            typeAttributes: { 
                label: { fieldName: 'OwnerName' }, 
                target: '_blank' 
            } 
        },
        { 
            label: 'Expected Owner', 
            fieldName: 'ExpectedAEUrl', 
            type: 'url', 
            typeAttributes: { 
                label: { fieldName: 'ExpectedAE' }, 
                target: '_blank' 
            },
            cellAttributes: { 
                iconName: { fieldName: 'aeIconName' }, 
                iconPosition: 'right',
                style: { fieldName: 'aeIconStyle' } 
            }
        },
        { 
            label: 'Current SA', 
            fieldName: 'SAUrl', 
            type: 'url', 
            typeAttributes: { 
                label: { fieldName: 'SA_Name__c' }, 
                target: '_blank' 
            } 
        },
        { 
            label: 'Expected SA', 
            fieldName: 'ExpectedSAUrl', 
            type: 'url', 
            typeAttributes: { 
                label: { fieldName: 'ExpectedSA' }, 
                target: '_blank' 
            },
            cellAttributes: { 
                iconName: { fieldName: 'saIconName' }, 
                iconPosition: 'right',
                style: { fieldName: 'saIconStyle' }  
            }
        },
        { 
            label: 'Current ADR', 
            fieldName: 'ADRUrl', 
            type: 'url', 
            typeAttributes: { 
                label: { fieldName: 'ADR_Name__c' }, 
                target: '_blank' 
            } 
        },
        { 
            label: 'Expected ADR', 
            fieldName: 'ExpectedADRUrl', 
            type: 'url', 
            typeAttributes: { 
                label: { fieldName: 'ExpectedADR' }, 
                target: '_blank' 
            },
            cellAttributes: { 
                iconName: { fieldName: 'adrIconName' }, 
                iconPosition: 'right',
                style: { fieldName: 'adrIconStyle' }  
            }
        },
        { 
            label: 'Created Date', 
            fieldName: 'CreatedDate', 
            type: 'date', 
            typeAttributes: { 
                year: 'numeric', 
                month: 'short', 
                day: '2-digit', 
                hour: '2-digit', 
                minute: '2-digit'
            },
            sortable: true // Add this property
        }
    ];

    @track mspColumns = [
        { 
            label: 'Name', 
            fieldName: 'NameUrl', 
            type: 'url', 
            typeAttributes: { 
                label: { fieldName: 'Name' }, 
                target: '_blank' 
            } 
        },
        { label: 'Billing State', fieldName: 'BillingState', type: 'text' },
        { 
            label: 'Current Owner', 
            fieldName: 'OwnerUrl', 
            type: 'url', 
            typeAttributes: { 
                label: { fieldName: 'OwnerName' }, 
                target: '_blank' 
            } 
        },
        { 
            label: 'Expected Owner', 
            fieldName: 'ExpectedAEUrl', 
            type: 'url', 
            typeAttributes: { 
                label: { fieldName: 'ExpectedAE' }, 
                target: '_blank' 
            },
            cellAttributes: { 
                iconName: { fieldName: 'ownerIconName' }, 
                iconPosition: 'right',
                style: { fieldName: 'ownerStyle' } 
            }
        },
        { 
            label: 'Created Date', 
            fieldName: 'CreatedDate', 
            type: 'date', 
            typeAttributes: { 
                year: 'numeric', 
                month: 'short', 
                day: '2-digit', 
                hour: '2-digit', 
                minute: '2-digit'
            },
            sortable: true // Add this property
        }
    ];

    @track stateSummaryColumns = [
        { label: 'Billing Country', fieldName: 'BillingCountry', type: 'text' },
        { label: 'Billing State', fieldName: 'BillingState', type: 'text' },
        { 
            label: 'AE', 
            fieldName: 'AEMismatchCount', 
            type: 'number',
            cellAttributes: { 
                class: { fieldName: 'aeColorClass' },
                style: { fieldName: 'aeStyle' }
            }
        },
        { 
            label: 'SA', 
            fieldName: 'SAMismatchCount', 
            type: 'number',
            cellAttributes: { 
                class: { fieldName: 'saColorClass' },
                style: { fieldName: 'saStyle' }
            }
        },
        { 
            label: 'ADR', 
            fieldName: 'ADRMismatchCount', 
            type: 'number',
            cellAttributes: { 
                class: { fieldName: 'adrColorClass' },
                style: { fieldName: 'adrStyle' }
            }
        },
        { label: 'Total Accounts', fieldName: 'TotalAccounts', type: 'number' },
        { 
            label: 'Copy IDs', 
            type: 'button',
            typeAttributes: { 
                iconName: 'utility:copy_to_clipboard',
                name: 'copyIds', 
                title: 'Copy Mismatched IDs', 
                disabled: { fieldName: 'disableCopy' },
                variant: 'bare'
            }
        }
    ];

    // Add a new column configuration for Japan accounts
@track japanColumns = [
    { 
        label: 'Name', 
        fieldName: 'NameUrl', 
        type: 'url', 
        typeAttributes: { 
            label: { fieldName: 'Name' }, 
            target: '_blank' 
        } 
    },
    { label: 'Billing State', fieldName: 'BillingState', type: 'text' },
    { 
        label: 'Current Owner', 
        fieldName: 'OwnerUrl', 
        type: 'url', 
        typeAttributes: { 
            label: { fieldName: 'OwnerName' }, 
            target: '_blank' 
        } 
    },
    { 
        label: 'Expected Owner', 
        fieldName: 'ExpectedAEUrl', 
        type: 'url', 
        typeAttributes: { 
            label: { fieldName: 'ExpectedAE' }, 
            target: '_blank' 
        },
        cellAttributes: { 
            iconName: { fieldName: 'aeIconName' }, 
            iconPosition: 'right',
            style: { fieldName: 'aeIconStyle' } 
        }
    },
    { 
        label: 'Current SA', 
        fieldName: 'SAUrl', 
        type: 'url', 
        typeAttributes: { 
            label: { fieldName: 'SA_Name__c' }, 
            target: '_blank' 
        } 
    },
    { 
        label: 'Expected SA', 
        fieldName: 'ExpectedSAUrl', 
        type: 'url', 
        typeAttributes: { 
            label: { fieldName: 'ExpectedSA' }, 
            target: '_blank' 
        },
        cellAttributes: { 
            iconName: { fieldName: 'saIconName' }, 
            iconPosition: 'right',
            style: { fieldName: 'saIconStyle' }  
        }
    },
    { 
        label: 'Created Date', 
        fieldName: 'CreatedDate', 
        type: 'date', 
        typeAttributes: { 
            year: 'numeric', 
            month: 'short', 
            day: '2-digit', 
            hour: '2-digit', 
            minute: '2-digit'
        },
        sortable: true // Add this property
    }
];

    handleActiveUsersChange(event) {
        this.isActiveUsersOnly = event.target.checked;
    }

    handleStartDateChange(event) {
        this.startDate = event.target.value;
    }

    handleEndDateChange(event) {
        this.endDate = event.target.value;
    }

    // Add the handler for row actions to the class
    handleRowAction(event) {
        const action = event.detail.action;
        const row = event.detail.row;
        
        if (action.name === 'copyIds') {
            this.copyToClipboard(row.MismatchedIds);
        }
    }

    // Add the copyToClipboard method
    copyToClipboard(text) {
        // Create a hidden input
        const hiddenInput = document.createElement('textarea');
        hiddenInput.value = text;
        document.body.appendChild(hiddenInput);
        
        // Select and copy the text
        hiddenInput.select();
        document.execCommand('copy');
        
        // Remove the hidden input
        document.body.removeChild(hiddenInput);
        
        // Show success toast
        this.showToast('Success', 'IDs copied to clipboard', 'success');
    }

    // Get Account object info
    @wire(getObjectInfo, { objectApiName: ACCOUNT_OBJECT })
    accountObjectInfo;

    // Get picklist values for Account Type field
    @wire(getPicklistValues, { recordTypeId: '$accountObjectInfo.data.defaultRecordTypeId', fieldApiName: TYPE_FIELD })
    typePicklistValues({ error, data }) {
        if (data) {
            // Add empty option first
            this.accountTypeOptions = [{ label: '--None--', value: '' }];
            // Add picklist options from the field
            this.accountTypeOptions = [...this.accountTypeOptions, ...data.values];
        } else if (error) {
            console.error('Error loading account type picklist values', error);
        }
    }

    handleBillingCountryChange(event) {
        this.billingCountry = event.target.value;
    }

    handleAccountTypeChange(event) {
        this.accountType = event.target.value;
    }

    handleSearch() {
        if (!this.billingCountry) {
            this.showToast('Error', 'Billing Country is required', 'error');
            return; // Stop execution if validation fails
        }
        
        if (!this.startDate || !this.endDate) {
            this.showToast('Error', 'Start Date and End Date are required', 'error');
            return; // Stop execution if validation fails
        }
        
        this.mismatchedMSPAccounts = [];
        this.mismatchedNonMSPAccounts = [];
        this.mismatchedJapanAccounts = [];
        // Default to United States if no country selected
        const country = this.billingCountry || 'United States';
        const type = this.accountType || '';

        this.isLoading = true;
        
        console.log('selectedAE@@'+ this.selectedAE);
        console.log('selectedOwner@@'+ this.selectedOwner);
        console.log('country@@'+ country);
        // Call Apex method to search mismatched accounts
        searchMismatchedAccounts({
            billingCountry: country,
            accountType: type,
            startDate: this.startDate,
            endDate: this.endDate,
            onlyActiveUsers: this.isActiveUsersOnly,
            selectedAE: this.selectedAE,
            selectedSA: this.selectedSA,
            selectedISR: this.selectedISR,
            selectedOwner: this.selectedOwner
        })
        .then(result => {
            this.mismatchCount = result.mismatchCount || 0;
            this.stateSummary = result.stateSummary || [];
            this.territoryAssignments = result.territoryAssignments || [];
            
            // Expected owners based on context
            const expectedMSPOwner = 'Zoe Gum';
            const expectedSaudiOwner = 'Vivek Khemani';
            
            // Map of representative names to their user IDs
            const userIdMap = result.userIdMap || {};

            // Helper function to get user URL from name
            const getUserUrl = (userName) => {
                // If we have a user ID for this name, use it
                if (userIdMap[userName]) {
                    return '/' + userIdMap[userName];
                }
                // If no ID is found for the user, use the fallback
                return '/one/one.app#/sObject/User/home';
            };

            // Update this helper function in the JS component
            const getExpectedRep = (state, role, postalCode, zipCodeSplit) => {
                if (!state) return '';
                
                // Special handling for NJ with zip code differentiation
                if (state === 'NJ' && postalCode) {
                    let njKey = 'NJ 2'; // Default to NJ 2
                    
                    // Check if postal code falls into NJ 1 category
                    if (postalCode.startsWith('070') || postalCode.startsWith('071') || postalCode.startsWith('072')) {
                        njKey = 'NJ 1';
                    }
                    
                    // Find the specific NJ territory based on zip code split
                    const njAssignment = this.territoryAssignments.find(ta => 
                        ta.State_Province__c && 
                        ta.State_Province__c.includes('NJ') && 
                        ta.Zip_Code_Split__c === njKey
                    );
                    
                    if (njAssignment) {
                        // Get the user ID based on role
                        let userId;
                        if (role === 'AE') userId = njAssignment.AE__c;
                        else if (role === 'SA') userId = njAssignment.SA__c;
                        else if (role === 'ADR') userId = njAssignment.ADR__c;
                        
                        // Find the user name from the ID
                        for (const [name, id] of Object.entries(userIdMap)) {
                            if (id === userId) return name;
                        }
                    }
                }
                
                // Special handling for CA with Northern/Southern California differentiation
                if (state === 'CA') {
                    // Default to Southern California
                    let caKey = 'Southern California';
                    
                    // Use the zipCodeSplit parameter if available
                    if (zipCodeSplit === 'Northern California') {
                        caKey = 'Northern California';
                    }
                    
                    // Find the specific CA territory based on region split
                    const caAssignment = this.territoryAssignments.find(ta => 
                        ta.State_Province__c && 
                        ta.State_Province__c.includes('CA') && 
                        ta.Zip_Code_Split__c === caKey
                    );
                    
                    if (caAssignment) {
                        // Get the user ID based on role
                        let userId;
                        if (role === 'AE') userId = caAssignment.AE__c;
                        else if (role === 'SA') userId = caAssignment.SA__c;
                        else if (role === 'ADR') userId = caAssignment.ADR__c;
                        
                        // Find the user name from the ID
                        for (const [name, id] of Object.entries(userIdMap)) {
                            if (id === userId) return name;
                        }
                    }
                }
                
                // Regular state-based lookup for other states
                const assignment = this.territoryAssignments.find(ta => {
                    // Check if this territory assignment covers the state
                    if (ta.State_Province__c) {
                        const states = ta.State_Province__c.split(';').map(s => s.trim());
                        return states.includes(state);
                    }
                    return false;
                });
                
                if (!assignment) return '';
                
                // Get the user ID based on role
                let userId;
                if (role === 'AE') userId = assignment.AE__c;
                else if (role === 'SA') userId = assignment.SA__c;
                else if (role === 'ADR') userId = assignment.ADR__c;
                
                // Find the user name from the ID
                for (const [name, id] of Object.entries(userIdMap)) {
                    if (id === userId) return name;
                }
                
                return '';
            };

            // Update the stateSummary to include disableCopy property
            this.stateSummary = (result.stateSummary || []).map(state => {
                const redBackgroundStyle = 'background-color: #ffcccb;';
    
                return {
                    ...state,
                    disableCopy: !state.MismatchedIds || state.MismatchedIds === '',
                    // Apply inline styles directly for cells with counts > 0
                    aeStyle: state.AEMismatchCount > 0 ? redBackgroundStyle : '',
                    saStyle: state.SAMismatchCount > 0 ? redBackgroundStyle : '',
                    adrStyle: state.ADRMismatchCount > 0 ? redBackgroundStyle : ''
                };
            });

            // Process and separate MSP and Non-MSP accounts
            if (result.mismatchedAccounts && result.mismatchedAccounts.length > 0) {
                // Format owner name for all accounts and add URL for name field
                const processedAccounts = result.mismatchedAccounts.map(acc => {
                    return {
                        ...acc,
                        OwnerName: acc.Owner?.Name || '',
                        NameUrl: '/' + acc.Id
                    };
                });

                if (country === 'Japan') {
                    // Find the Japan territory assignment
                    const japanTerritory = this.territoryAssignments.find(ta => 
                        ta.Country__c === 'Japan'
                    );
                    
                    // Get the expected AE and SA names
                    let expectedAEName = '';
                    let expectedSAName = '';
                    
                    // Find the user names from the user ID map
                    if (japanTerritory) {
                        for (const [name, id] of Object.entries(userIdMap)) {
                            if (id === japanTerritory.AE__c) expectedAEName = name;
                            if (id === japanTerritory.SA__c) expectedSAName = name;
                        }
                    }
                    
                    this.mismatchedJapanAccounts = processedAccounts.map(acc => {
                        return {
                            ...acc,
                            OwnerUrl: acc.OwnerId ? '/' + acc.OwnerId : null,
                            SAUrl: acc.SA__c ? '/' + acc.SA__c : null,
                            // Add expected representatives
                            ExpectedAE: expectedAEName || '',
                            ExpectedSA: expectedSAName || '',
                            // Add URLs for expected representatives
                            ExpectedAEUrl: expectedAEName ? getUserUrl(expectedAEName) : null,
                            ExpectedSAUrl: expectedSAName ? getUserUrl(expectedSAName) : null,
                            // Fix the comparison logic for warning icons
                            aeIconName: (acc.Owner?.Name !== expectedAEName && expectedAEName) ? 'utility:warning' : '',
                            saIconName: (acc.SA_Name__c !== expectedSAName && expectedSAName) ? 'utility:warning' : '',
                            // Fix the style conditional logic
                            aeIconStyle: (acc.Owner?.Name !== expectedAEName && expectedAEName) ? 'background-color: #ffcccb;' : '', 
                            saIconStyle: (acc.SA_Name__c !== expectedSAName && expectedSAName) ? 'background-color: #ffcccb;' : '' 
                        };
                    });
                    this.mismatchedNonMSPAccounts = [];
                }
                
                if (country === 'Saudi Arabia') {

                    // For Saudi Arabia, all accounts are displayed with expected owner = Vivek Khemani
                    this.mismatchedMSPAccounts = processedAccounts.map(acc => {
                        return {
                            ...acc,
                            ExpectedAE: expectedSaudiOwner || '',
                            OwnerUrl: acc.OwnerId ? '/' + acc.OwnerId : null,
                            ExpectedOwner: expectedSaudiOwner,
                            ExpectedOwnerUrl: getUserUrl(expectedSaudiOwner),
                            ExpectedAEUrl: getUserUrl(expectedSaudiOwner),
                           // ExpectedAEUrl: expectedAEName ? getUserUrl(expectedAEName) : null,
                            ownerIconName: acc.Owner?.Name !== expectedSaudiOwner ? 'utility:warning' : '',
                            ownerStyle: acc.Owner?.Name !== expectedSaudiOwner ? 'background-color: #ffcccb;' : '' 
                        };
                    });
                    this.mismatchedNonMSPAccounts = [];
                } else {
                    // In your handleSearch method, replace the MSP accounts processing section with this:
                    if (country === 'United States') {
                        // Simple approach: just filter for MSP accounts without additional filtering
                        this.mismatchedMSPAccounts = processedAccounts
                            .filter(acc => acc.Type === 'MSP Account')
                            .map(acc => {
                                return {
                                    ...acc,
                                    ExpectedAE: expectedMSPOwner || '',
                                    OwnerUrl: acc.OwnerId ? '/' + acc.OwnerId : null,
                                    ExpectedOwner: expectedMSPOwner,
                                    ExpectedOwnerUrl: getUserUrl(expectedMSPOwner),
                                    ExpectedAEUrl: getUserUrl(expectedMSPOwner),
                                    ownerIconName: 'utility:warning', // Always show warning since backend only returns mismatches
                                    ownerStyle: 'background-color: #ffcccb;' // Always highlight since backend only returns mismatches
                                };
                            });
                        
                        console.log('MSP Accounts in processed accounts:', processedAccounts.filter(acc => acc.Type === 'MSP Account').length);
                        console.log('MSP Accounts after mapping:', this.mismatchedMSPAccounts.length);
                    }
                    
                    // In the mapping of Non-MSP accounts, change this:
                    this.mismatchedNonMSPAccounts = processedAccounts
                    .filter(acc => acc.Type !== 'MSP Account' && country == 'United States')
                    .map(acc => {
                        // Get expected representatives based on state from territory assignments
                        const expectedAE = getExpectedRep(acc.BillingState, 'AE', acc.BillingPostalCode, acc.Zip_Code_Split__c);
                        const expectedSA = getExpectedRep(acc.BillingState, 'SA', acc.BillingPostalCode, acc.Zip_Code_Split__c);
                        const expectedADR = getExpectedRep(acc.BillingState, 'ADR', acc.BillingPostalCode, acc.Zip_Code_Split__c);
                        
                        return {
                            ...acc,
                            OwnerUrl: acc.OwnerId ? '/' + acc.OwnerId : null,
                            SAUrl: acc.SA__c ? '/' + acc.SA__c : null,
                            ADRUrl: acc.ADR__c ? '/' + acc.ADR__c : null,
                            // Add expected representatives
                            ExpectedAE: expectedAE || '',
                            ExpectedSA: expectedSA || '',
                            ExpectedADR: expectedADR || '',
                            // Add URLs for expected representatives
                            ExpectedAEUrl: expectedAE ? getUserUrl(expectedAE) : null,
                            ExpectedSAUrl: expectedSA ? getUserUrl(expectedSA) : null,
                            ExpectedADRUrl: expectedADR ? getUserUrl(expectedADR) : null,
                            // Fix the comparison logic for warning icons
                            aeIconName: (acc.Owner?.Name !== expectedAE && expectedAE) ? 'utility:warning' : '',
                            saIconName: (acc.SA_Name__c !== expectedSA && expectedSA) ? 'utility:warning' : '',
                            adrIconName: (acc.ADR_Name__c !== expectedADR && expectedADR) ? 'utility:warning' : '',
                            // Fix the style conditional logic
                            aeIconStyle: (acc.Owner?.Name !== expectedAE && expectedAE) ? 'background-color: #ffcccb;' : '', 
                            saIconStyle: (acc.SA_Name__c !== expectedSA && expectedSA) ? 'background-color: #ffcccb;' : '', 
                            adrIconStyle: (acc.ADR_Name__c !== expectedADR && expectedADR) ? 'background-color: #ffcccb;' : ''
                        };
                    });
                }
                this.showToast('Success', `Found ${this.mismatchCount} mismatched accounts`, 'success');
            } else {
                this.mismatchedMSPAccounts = [];
                this.mismatchedNonMSPAccounts = [];
                this.mismatchedJapanAccounts = [];
                this.showToast('Info', 'No mismatched accounts found with the given criteria', 'info');
            }
            
            this.isLoading = false;
        })
        .catch(error => {
            this.isLoading = false;
            this.showToast('Error', error.body.message, 'error');
            console.error('Error searching accounts: ', error);
        });
    }

    showToast(title, message, variant) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(evt);
    }

    doSorting(event) {
        const tableType = event.currentTarget.dataset.tabletype;
        const fieldName = event.detail.fieldName;
        const sortDirection = event.detail.sortDirection;
        
        // Update the sorting properties for the specific table
        if (tableType === 'msp') {
            this.sortByMSP = fieldName;
            this.sortDirectionMSP = sortDirection;
            this.mismatchedMSPAccounts = this.sortDataset(this.mismatchedMSPAccounts, fieldName, sortDirection);
        } else if (tableType === 'japan') {
            this.sortByJapan = fieldName;
            this.sortDirectionJapan = sortDirection;
            this.mismatchedJapanAccounts = this.sortDataset(this.mismatchedJapanAccounts, fieldName, sortDirection);
        } else if (tableType === 'nonmsp') {
            this.sortByNonMSP = fieldName;
            this.sortDirectionNonMSP = sortDirection;
            this.mismatchedNonMSPAccounts = this.sortDataset(this.mismatchedNonMSPAccounts, fieldName, sortDirection);
        }
    }
    
    // Update the sortDataset method to take the sorting field and direction as parameters
    sortDataset(dataToSort, sortBy, sortDirection) {
        // Create a deep copy of the data
        let parseData = JSON.parse(JSON.stringify(dataToSort));
        
        // Define the value getter function
        let keyValue = (a) => {
            return a[sortBy];
        };
        
        // Determine sort direction
        let isReverse = sortDirection === 'asc' ? 1 : -1;
        
        // Sort the data
        parseData.sort((x, y) => {
            // Handle null or undefined values
            let xValue = keyValue(x) !== undefined && keyValue(x) !== null ? keyValue(x) : '';
            let yValue = keyValue(y) !== undefined && keyValue(y) !== null ? keyValue(y) : '';
            
            // Special handling for date fields
            if (sortBy === 'CreatedDate') {
                xValue = xValue ? new Date(xValue).getTime() : 0;
                yValue = yValue ? new Date(yValue).getTime() : 0;
            }
            
            // Compare the values
            return isReverse * ((xValue > yValue) - (yValue > xValue));
        });
        
        return parseData;
    }


     updateConfig = {
        OWNER: {
            method: leadOwnersUpdate,
            expectedUrlField: 'ExpectedAEUrl',
            currentUrlField: 'OwnerUrl',
            fieldName: 'Owner',
            successMessage: 'Owner updated successfully'
        },
        SA: {
            method: leadSAUpdate,
            expectedUrlField: 'ExpectedSAUrl',
            currentUrlField: 'SAUrl',
            fieldName: 'SA',
            successMessage: 'SA updated successfully'
        },
        ISR: {
            method: leadADRsUpdate,
            expectedUrlField: 'ExpectedADRUrl',
            currentUrlField: 'ADRUrl',
            fieldName: 'ISR',
            successMessage: 'ISR updated successfully'
        },
        AE: {
            method: leadAEsUpdate,
            expectedUrlField: 'ExpectedAEUrl',
            currentUrlField: 'AEUrl',
            fieldName: 'AE',
            successMessage: 'AE updated successfully'
        },
        // For Non-PR Owner updates (uses ADR fields)
        OWNER_NON_PR: {
            method: leadOwnersUpdate,
            expectedUrlField: 'ExpectedAEUrl',
            currentUrlField: 'AEUrl',
            fieldName: 'Owner',
            successMessage: 'Owner updated successfully'
        },
        ISR_NON_PR: {
            method: leadADRsUpdate,
            expectedUrlField: 'ExpectedADRUrl',
            currentUrlField: 'CurrentADRNameUrl',
            fieldName: 'Owner',
            successMessage: 'Owner updated successfully'
        }
    };

    // ... (keep all your existing properties and column definitions) ...

    /**
     * Generic method to handle bulk updates
     * @param {Array} selectedRows - Array of selected rows
     * @param {String} updateType - Type of update (OWNER, SA, ADR, AE, OWNER_NON_PR)
     * @param {Boolean} showConfirmation - Whether to show confirmation popup
     */
    handleBulkUpdate(selectedRows, updateType, showConfirmation = true) {
        if (selectedRows.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }

        if (showConfirmation) {
            this.pendingUpdate = { selectedRows, updateType };
            this.popupMessage = `Are you sure you want to update ${updateType} for the selected records?`;
            this.showConfirmPopup = true;
            return;
        }

        //this.performUpdate(selectedRows, updateType);
    }

    /**
     * Perform the actual update operation
     * @param {Array} selectedRows - Array of selected rows
     * @param {String} updateType - Type of update
     */
    performUpdate(selectedRows, updateType) {
        const config = this.updateConfig[updateType];
        
        if (!config) {
            this.showToast('Error', 'Invalid update type', 'error');
            return;
        }

        const updateData = this.prepareUpdateData(selectedRows, config);
        
        if (updateData.length === 0) {
            this.showToast('Warning', `No selected records have an expected ${config.fieldName} defined`, 'warning');
            return;
        }

        this.executeUpdate(updateData, config);
    }

    /**
     * Prepare update data based on configuration
     * @param {Array} selectedRows - Array of selected rows
     * @param {Object} config - Update configuration
     * @returns {Array} Prepared update data
     */
    prepareUpdateData(selectedRows, config) {
        return selectedRows.map(row => ({
            Id: row.Id,
            newId: row[config.expectedUrlField] ? row[config.expectedUrlField].replace(/^\//, '') : '',
            oldId: row[config.currentUrlField] ? row[config.currentUrlField].replace(/^\//, '') : ''
        })).filter(item => item.newId && item.newId !== item.oldId);
    }

    /**
     * Execute the update operation
     * @param {Array} updateData - Prepared update data
     * @param {Object} config - Update configuration
     */
     executeUpdate(updateData, config) {
        this.isLoading = true;
        this.showProcessingMessage = true; // Show the banner
        this.processingMessage = 'Processing your update. You’ll be notified once it’s complete.';
        const updateDataJson = JSON.stringify(updateData);

        config.method({ updateDataJson }) // Assumes config.method is an Apex call
            .then(jobId => {
                // Disable bulk update buttons
               this.isBulkUpdateDisabled = true;
                this.isBulkUpdateDisabledNonPR = true;
                this.isBulkUpdateDisabledJapan = true;
                this.isLoading = false; // Optionally keep true until polling completes
                // Start polling
                this.pollJobStatus(jobId, config);
            })
            .catch(error => {
                this.showProcessingMessage = false; // Hide the banner
                this.resetSelections();
                console.error(`Error updating ${config.fieldName}:`, error);
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error',
                        message: error.body?.message || 'Update failed',
                        variant: 'error',
                        mode: 'dismissable'
                    })
                );
                this.isLoading = false;
            });
    }

    pollJobStatus(jobId, config) {
        if (!jobId) {
            this.showProcessingMessage = false; // Hide the banner
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Unable to track update job.',
                    variant: 'error',
                    mode: 'dismissable'
                })
            );
            this.isLoading = false;
            return;
        }

        const poll = () => {
            getJobStatus({ jobId })
                .then(status => {
                    const state = status?.status;
                    if (state === 'Completed') {
                        this.showProcessingMessage = false; // Hide the banner
                        this.dispatchEvent(
                            new ShowToastEvent({
                                title: 'Success',
                                message: config.successMessage,
                                variant: 'success',
                                mode: 'dismissable'
                            })
                        );
                        this.handleSearch();
                        this.resetSelections();
                        this.isLoading = false;
                    } else if (state === 'Failed' || state === 'Aborted' || state === 'Error') {
                        this.showProcessingMessage = false; // Hide the banner
                        const errCount = status?.errors || 0;
                        this.dispatchEvent(
                            new ShowToastEvent({
                                title: 'Error',
                                message: `Update failed. Errors: ${errCount}`,
                                variant: 'error',
                                mode: 'dismissable'
                            })
                        );
                        this.resetSelections();
                        this.isLoading = false;
                    } else {
                        // Still processing, keep polling
                        setTimeout(poll, 1500);
                    }
                })
                .catch(() => {
                    // Retry on transient errors
                    setTimeout(poll, 2000);
                });
        };
        poll();
    }

    /**
     * Reset all selections after update
     */
    resetSelections() {
        this.selectedMSPRows = [];
        this.selectedMSPRowsDisplay = [];
        this.isBulkUpdateDisabled = true;
        this.selectedNonPRRowsDisplay = [];
        this.selectedRowsNonPR = [];
        this.isBulkUpdateDisabledNonPR = true;
        this.selectedJapanRowsDisplay = [];
        this.selectedRowsJapan = [];
        this.isBulkUpdateDisabledJapan = true;
        this.isLoading = false;
    }

    // MSP Table Update Handlers
    handleBulkUpdateOwner() {
        this.handleBulkUpdate(this.selectedMSPRows, 'OWNER');
    }

    handleBulkUpdateSA() {
        this.handleBulkUpdate(this.selectedMSPRows, 'SA');
    }

    handleBulkUpdateADR() {
        this.handleBulkUpdate(this.selectedMSPRows, 'ISR');
    }

    // Non-PR Table Update Handlers
    handleBulkUpdateNonMSPOwner() {
        this.handleBulkUpdate(this.selectedRowsNonPR, 'OWNER_NON_PR');
    }

    handleBulkUpdateNonMSPISR() {
        this.handleBulkUpdate(this.selectedRowsNonPR, 'ISR_NON_PR');
    }

    handleBulkUpdateNonMSPSA() {
        this.handleBulkUpdate(this.selectedRowsNonPR, 'SA', true); // Show confirmation
    }

    // handleBulkUpdateNonMSPAE() {
    //     this.handleBulkUpdate(this.selectedRowsNonPR, 'AE');
    // }

    // Japan Table Update Handlers
    handleBulkUpdateJapanOwner() {
        this.handleBulkUpdate(this.selectedRowsJapan, 'OWNER');
    }

    handleBulkUpdateJapanSA() {
        this.handleBulkUpdate(this.selectedRowsJapan, 'SA');
    }

    // Confirmation Dialog Handlers
    handleConfirmSA() {
        this.showConfirmPopup = false;
        if (this.pendingUpdate) {
            this.performUpdate(this.pendingUpdate.selectedRows, this.pendingUpdate.updateType);
            this.pendingUpdate = null;
        }
    }

    handleCancelSA() {
        this.showConfirmPopup = false;
        this.pendingUpdate = null;
    }

    // Helper method for creating CSV downloads with dynamic configuration
    exportToCSV(tableType) {
        const exportConfig = {
            MSP: {
                data: this.mismatchedMSPAccounts,
                columns: this.mspColumns,
                fileName: 'MSP_Mismatched_Accounts'
            },
            NON_MSP: {
                data: this.mismatchedNonMSPAccounts,
                columns: this.nonMSPColumns,
                fileName: 'Non_MSP_Mismatched_Accounts'
            },
            JAPAN: {
                data: this.mismatchedJapanAccounts,
                columns: this.japanColumns,
                fileName: 'Japan_Mismatched_Accounts'
            }
        };

        const config = exportConfig[tableType];
        if (config) {
            this.downloadCSVFile(config.data, config.columns, config.fileName);
        }
    }

    // Simplified export methods
    exportPRToCSV() {
        this.exportToCSV('MSP');
    }

    exportNonPRToCSV() {
        this.exportToCSV('NON_MSP');
    }

    exportJapanToCSV() {
        this.exportToCSV('JAPAN');
    }

    // ... (keep all your existing methods like handleSearch, showToast, etc.) ...

    handleActiveUsersChange(event) {
        this.isActiveUsersOnly = event.target.checked;
    }

    handleStartDateChange(event) {
        this.startDate = event.target.value;
    }

    handleEndDateChange(event) {
        this.endDate = event.target.value;
    }

    get showMSPTable() {
        return this.mismatchedMSPAccounts && this.mismatchedMSPAccounts.length > 0;
    }

    get showNonMSPTable() {
        return this.mismatchedNonMSPAccounts && this.mismatchedNonMSPAccounts.length > 0;
    }

    get showJapanTable() {
        return this.mismatchedJapanAccounts && this.mismatchedJapanAccounts.length > 0;
    }

    // Row selection handlers
    handleMSPRowSelection(event) {
        const selectedRows = event.detail.selectedRows;
        this.selectedMSPRowsDisplay = selectedRows.map(row => row.Id);
        this.selectedMSPRows = selectedRows;
        this.isBulkUpdateDisabled = this.selectedMSPRows.length === 0;
    }

    handleRowSelectionNonPR(event) {
        const selectedRows = event.detail.selectedRows;
        this.selectedNonPRRowsDisplay = selectedRows.map(row => row.Id);
        this.selectedRowsNonPR = selectedRows;
        this.isBulkUpdateDisabledNonPR = this.selectedRowsNonPR.length === 0;
    }

    handleJapanRowSelection(event) {
        const selectedRows = event.detail.selectedRows;
        this.selectedJapanRowsDisplay = selectedRows.map(row => row.Id);
        this.selectedRowsJapan = selectedRows;
        this.isBulkUpdateDisabledJapan = this.selectedRowsJapan.length === 0;
    }

    downloadCSVFile(data, columns, fileName) {
        if (!data || !data.length) {
            this.showToast('Error', 'No data available to download.', 'error');
            return;
        }

        const columnHeaders = columns.map(col => col.label || col.fieldName);
        const columnKeys = columns.map(col => col.fieldName);

        let csvContent = columnHeaders.join(',') + '\n';

        data.forEach(record => {
            const row = columnKeys.map(key => {
                let value = record[key];
                if (value === null || value === undefined) value = '';
                else {
                    value = String(value);
                    // Remove leading forward slash if it exists
                    if (value.startsWith('/')) {
                        value = value.substring(1);
                    }
                    // Then escape quotes for CSV
                    value = value.replace(/"/g, '""');
                }
            return `"${value}"`;
            });
            csvContent += row.join(',') + '\n';
        });

        // Create and trigger download
        const element = document.createElement('a');
        element.setAttribute('href', 'data:text/csv;charset=utf-8,' + encodeURIComponent(csvContent));
        element.setAttribute('download', `${fileName}.csv`);
        element.style.display = 'none';

        // Use this.template.host instead of document.body for LWC
        this.template.host.appendChild(element);
        element.click();
        this.template.host.removeChild(element);
    }

    handleOnchangeAE(event){
        this.selectedAE = event.detail.recordId;
    }

    handleOnchangeSA(event){
        this.selectedSA = event.detail.recordId;
    }

    handleOnchangeISR(event){
        this.selectedISR = event.detail.recordId;
    }

    handleOnchangeOwner(event){
        this.selectedOwner = event.detail.recordId;
    }
}