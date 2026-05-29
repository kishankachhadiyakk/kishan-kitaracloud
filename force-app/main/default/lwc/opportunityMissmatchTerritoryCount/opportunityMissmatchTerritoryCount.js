import { LightningElement, track, wire } from 'lwc';
import searchMismatchedOpportunities from '@salesforce/apex/AccountStateCompareController.searchMismatchedOpportunities';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getJobStatus from '@salesforce/apex/AccountStateCompareController.getJobStatus';

import opportunityOwnersUpdate from '@salesforce/apex/AccountStateCompareController.updateOpportunityOwners';
import opportunitySAUpdate from '@salesforce/apex/AccountStateCompareController.updateOpportunitySA';
import opportunityADRsUpdate from '@salesforce/apex/AccountStateCompareController.updateOpportunityADR';
import opportunityAEsUpdate from '@salesforce/apex/AccountStateCompareController.updateOpportunityAE';


export default class OpportunityMissmatchTerritoryCount extends LightningElement {
    @track billingCountryCode = '';
    @track showProcessingMessage = false;
    @track processingMessage = '';
    @track mismatchedMSPAccounts = [];
    @track mismatchedNonMSPAccounts = [];
    @track mismatchedJapanAccounts = [];
    @track isLoading = false;
    @track mismatchCount = 0;
    @track stateSummary = [];
    @track territoryMappings = {};
    @track startDate = '';
    @track endDate = '';
    @track sortByMSP;
    @track sortDirectionMSP;
    @track sortByNonMSP;
    @track sortDirectionNonMSP;
    @track sortByJapan;
    @track sortDirectionJapan;
    @track isActiveUsersOnly = false;

    // Selection tracking properties
    @track selectedMSPRows = [];
    @track selectedMSPRowsDisplay = [];
    @track isBulkUpdateDisabled = true;

    @track selectedNonMSPRowsDisplay = [];
    @track selectedRowsNonMSP = [];
    @track isBulkUpdateDisabledNonMSP = true;

    @track selectedJapanRowsDisplay = [];
    @track selectedRowsJapan = [];
    @track isBulkUpdateDisabledJapan = true;

    @track showConfirmPopup = false;
    @track popupMessage = '';
    @track selectedAE;
    @track selectedSA;
    @track selectedCAM;
    @track selectedOwner;
    @track pendingUpdate = null;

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

    // Define columns for MSP accounts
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
        { label: 'Billing State', fieldName: 'Billing_Address__StateCode__s', type: 'text' },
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
            fieldName: 'ExpectedOwnerUrl', 
            type: 'url',
            typeAttributes: { 
                label: { fieldName: 'ExpectedOwner' },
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
        { label: 'Billing State', fieldName: 'Billing_Address__StateCode__s', type: 'text' },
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
                iconPosition: 'right' ,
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
            label: 'Current CAM', 
            fieldName: 'ADRUrl', 
            type: 'url',
            typeAttributes: { 
                label: { fieldName: 'CAM_Name__c' },
                target: '_blank'
                
            }
        },
        { 
            label: 'Expected CAM', 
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

    // Updated country options - only United States and Saudi Arabia
    countryOptions = [
        { label: 'United States', value: 'US' },
        { label: 'Saudi Arabia', value: 'SA' },
        { label: 'Japan', value: 'JP' }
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


    // Getter to show the MSP accounts table only if there are MSP accounts
    get showMSPTable() {
        return this.mismatchedMSPAccounts && this.mismatchedMSPAccounts.length > 0;
    }

    // Getter to show the non-MSP accounts table only if there are non-MSP accounts
    get showNonMSPTable() {
        return this.mismatchedNonMSPAccounts && this.mismatchedNonMSPAccounts.length > 0;
    }

    get showJapanTable() {
        return this.mismatchedJapanAccounts && this.mismatchedJapanAccounts.length > 0;
    }

    handleSearch() {
        this.mismatchedJapanAccounts = [];
        this.mismatchedMSPAccounts = [];
        this.mismatchedNonMSPAccounts = [];
        if (!this.billingCountryCode) {
            this.showToast('Error', 'Billing Country is required', 'error');
            return;
        }
        if (!this.startDate || !this.endDate) {
            this.showToast('Error', 'Start Date and End Date are required', 'error');
            return; // Stop execution if validation fails
        }
        // Default to United States if no country selected
        const country = this.billingCountryCode || 'US';
    
        this.isLoading = true;
        
        // Call Apex method to search mismatched accounts
        searchMismatchedOpportunities({
            billingCountryCode: country,
            startDate: this.startDate,
            endDate: this.endDate,
            onlyActiveUsers: this.isActiveUsersOnly,
            selectedAE: this.selectedAE,
            selectedSA: this.selectedSA,
            selectedCAM: this.selectedCAM,
            selectedOwner: this.selectedOwner
        })
        .then(result => {
            this.mismatchCount = result.mismatchCount || 0;
            this.stateSummary = result.stateSummary || [];
            
            this.territoryMappings = result.territoryMappings || {};
    
            // Expected owners for special cases
            const expectedMSPOwner = 'Zoe Gum';
            const expectedSaudiOwner = 'Vivek Khemani';
            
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
    
            // Helper function to get user URL from name
            const getUserUrl = (userName) => {
                // If we have a user ID for this name, use it
                if (result.userIdMap && result.userIdMap[userName]) {
                    return '/' + result.userIdMap[userName];
                }
                // If no ID is found for the user, use the fallback
                return '/one/one.app#/sObject/User/home';
            };
            const previousOwnerInfo = result.previousOwnerInfo || {};
            // Process and separate MSP and Non-MSP accounts
            if (result.mismatchedAccounts && result.mismatchedAccounts.length > 0) {
                // Format owner name for all accounts and add URL for name field
                const processedAccounts = result.mismatchedAccounts.map(acc => {
                    return {
                        ...acc,
                        OwnerName: acc.Owner?.Name || '',
                        NameUrl: '/' + acc.Id,
                        OwnerUrl: acc.OwnerId ? '/' + acc.OwnerId : null
                    };
                });
    
                // In the handleSearch method, update the Japan handling section:
                if (country === 'JP') {
                    // Clear other account arrays to ensure proper display
                    this.mismatchedMSPAccounts = [];
                    this.mismatchedNonMSPAccounts = [];
                    
                    // Get the Japan territory mapping
                    const japanMapping = this.territoryMappings['Japan'] || {AE: '', SA: ''};
                    
                    // Get the expected AE and SA names
                    const expectedAEName = japanMapping.AE || '';
                    const expectedSAName = japanMapping.SA || '';
                    
                    this.mismatchedJapanAccounts = processedAccounts.map(acc => {
                        const historyInfo = previousOwnerInfo[acc.Id] || {};
                        return {
                            ...acc,
                            OwnerUrl: acc.OwnerId ? '/' + acc.OwnerId : null,
                            LastModifiedByURL: acc.LastModifiedById ? '/' + acc.LastModifiedById : null,
                            PreviousOwnerName: historyInfo.PreviousOwnerName || '',
                            PreviousOwnerId: historyInfo.PreviousOwnerId || '',
                            PreviousOwnerUrl: historyInfo.PreviousOwnerId ? '/' + historyInfo.PreviousOwnerId : null,
                            SAUrl: acc.SA__c ? '/' + acc.SA__c : null,
                            // Add expected representatives
                            ExpectedAE: expectedAEName,
                            ExpectedSA: expectedSAName,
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
                } else if (country === 'SA') {
                    // Clear other account arrays to ensure proper display
                    this.mismatchedNonMSPAccounts = [];
                    this.mismatchedJapanAccounts = [];
                    
                    // For Saudi Arabia, all accounts are displayed with expected owner = Vivek Khemani
                    this.mismatchedMSPAccounts = processedAccounts.map(acc => {
                        const historyInfo = previousOwnerInfo[acc.Id] || {};
                        return {
                            ...acc,
                            ExpectedOwner: expectedSaudiOwner,
                            LastModifiedByURL: acc.LastModifiedById ? '/' + acc.LastModifiedById : null,
                            PreviousOwnerName: historyInfo.PreviousOwnerName || '',
                            PreviousOwnerId: historyInfo.PreviousOwnerId || '',
                            PreviousOwnerUrl: historyInfo.PreviousOwnerId ? '/' + historyInfo.PreviousOwnerId : null,
                            ExpectedOwnerUrl: getUserUrl(expectedSaudiOwner),
                            ownerIconName: acc.Owner?.Name !== expectedSaudiOwner ? 'utility:warning' : '',
                            ownerStyle: acc.Owner?.Name !== expectedSaudiOwner ? 'background-color: #ffcccb;' : ''
                        };
                    });
                } else {
                    this.mismatchedJapanAccounts = [];
                    // For United States, separate MSP and non-MSP accounts
                    this.mismatchedMSPAccounts = processedAccounts
                        .filter(acc => acc.Account.Type === 'MSP Account')
                        .map(acc => {
                            const historyInfo = previousOwnerInfo[acc.Id] || {};
                            return {
                                ...acc,
                                ExpectedOwner: expectedMSPOwner,
                                LastModifiedByURL: acc.LastModifiedById ? '/' + acc.LastModifiedById : null,
                                PreviousOwnerName: historyInfo.PreviousOwnerName || '',
                            PreviousOwnerId: historyInfo.PreviousOwnerId || '',
                            PreviousOwnerUrl: historyInfo.PreviousOwnerId ? '/' + historyInfo.PreviousOwnerId : null,
                                ExpectedOwnerUrl: getUserUrl(expectedMSPOwner),
                                ownerIconName: acc.Owner?.Name !== expectedMSPOwner ? 'utility:warning' : '',
                                ownerStyle: acc.Owner?.Name !== expectedMSPOwner ? 'background-color: #ffcccb;' : ''
                            };
                        });
                    
                    // Process non-MSP accounts - use territory mapping from territoryAssignments
                    this.mismatchedNonMSPAccounts = processedAccounts
                    .filter(acc => acc.Account.Type !== 'MSP Account')
                    .map(acc => {
                        // Get state code from the account
                        const stateCode = acc.Billing_Address__StateCode__s;
                        let expectedReps = {};
                        
                        // Special handling for NJ based on zip code
                        if (stateCode === 'NJ' && acc.Billing_Address__PostalCode__s) {
                            const postalCode = acc.Billing_Address__PostalCode__s;
                            console.log('Processing NJ opportunity with postal code:', postalCode);
                            
                            if (postalCode.startsWith('070') || 
                                postalCode.startsWith('071') || 
                                postalCode.startsWith('072')) {
                                console.log('Using NJ 1 territory for zip:', postalCode);
                                // Use territoryAssignments with key 'NJ_NJ 1'
                                expectedReps = result.territoryAssignments['NJ_NJ 1'] || {};
                            } else {
                                console.log('Using NJ 2 territory for zip:', postalCode);
                                // Use territoryAssignments with key 'NJ_NJ 2'
                                expectedReps = result.territoryAssignments['NJ_NJ 2'] || {};
                            }
                        } 
                        // Special handling for CA based on zip code split
                        else if (stateCode === 'CA' && acc.Zip_Code_Split__c) {
                            const zipCodeSplit = acc.Zip_Code_Split__c;
                            console.log('Processing CA opportunity with zip code split:', zipCodeSplit);
                            
                            if (zipCodeSplit === 'Northern California') {
                                console.log('Using Northern California territory');
                                // Use territoryAssignments with key 'CA_Northern California'
                                expectedReps = result.territoryAssignments['CA_Northern California'] || {};
                            } else if (zipCodeSplit === 'Southern California') {
                                console.log('Using Southern California territory');
                                // Use territoryAssignments with key 'CA_Southern California'
                                expectedReps = result.territoryAssignments['CA_Southern California'] || {};
                            }
                        } else {
                            // For non-NJ and non-CA states
                            expectedReps = result.territoryAssignments[stateCode] || {};
                        }
                        
                        // Get the expected representatives from the territory assignment
                        const expectedAE = expectedReps.AEName || '';
                        const expectedSA = expectedReps.SAName || '';
                        const expectedADR = expectedReps.CAMName || '';
                        const historyInfo = previousOwnerInfo[acc.Id] || {};
                        return {
                            ...acc,
                            SAUrl: acc.SA__c ? '/' + acc.SA__c : null,
                            LastModifiedByURL: acc.LastModifiedById ? '/' + acc.LastModifiedById : null,
                            PreviousOwnerName: historyInfo.PreviousOwnerName || '',
                            PreviousOwnerId: historyInfo.PreviousOwnerId || '',
                            PreviousOwnerUrl: historyInfo.PreviousOwnerId ? '/' + historyInfo.PreviousOwnerId : null,
                            ADRUrl: acc.CAM__c ? '/' + acc.CAM__c : null,
                            ExpectedAE: expectedAE,
                            ExpectedAEUrl: expectedAE ? getUserUrl(expectedAE) : null,
                            ExpectedSA: expectedSA,
                            ExpectedSAUrl: expectedSA ? getUserUrl(expectedSA) : null,
                            ExpectedADR: expectedADR,
                            ExpectedADRUrl: expectedADR ? getUserUrl(expectedADR) : null,
                            aeIconName: (acc.Owner?.Name !== expectedAE && expectedAE) ? 'utility:warning' : '',
                            saIconName: (acc.SA_Name__c !== expectedSA && expectedSA) ? 'utility:warning' : '',
                            adrIconName: (acc.CAM_Name__c !== expectedADR && expectedADR) ? 'utility:warning' : '',
                            aeIconStyle: (acc.Owner?.Name !== expectedAE && expectedAE) ? 'background-color: #ffcccb;' : '', 
                            saIconStyle: (acc.SA_Name__c !== expectedSA && expectedSA) ? 'background-color: #ffcccb;' : '', 
                            adrIconStyle: (acc.CAM_Name__c !== expectedADR && expectedADR) ? 'background-color: #ffcccb;' : '' 
                        };
                    });
                }
                
                this.showToast('Success', `Found ${this.mismatchCount} mismatched opportunities`, 'success');
            } else {
                this.mismatchedMSPAccounts = [];
                this.mismatchedNonMSPAccounts = [];
                this.showToast('Info', 'No mismatched opportunities found with the given criteria', 'info');
            }
            
            this.isLoading = false;
        })
        .catch(error => {
            this.isLoading = false;
            this.showToast('Error', error.body.message, 'error');
            console.error('Error searching accounts: ', error);
        });
    }

    findUserIdByName(userIdMap, userName) {
        if (!userIdMap || !userName) return null;
        return userIdMap[userName] || null;
    }

    // Handler for the copy IDs button
    handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        
        if (actionName === 'copyIds') {
            // Copy the mismatched IDs to clipboard
            if (row.MismatchedIds) {
                this.copyTextToClipboard(row.MismatchedIds);
                this.showToast('Success', 'IDs copied to clipboard', 'success');
            }
        }
    }

    // Helper to copy text to clipboard
    copyTextToClipboard(text) {
        const textArea = document.createElement('textarea');
        textArea.value = text;
        document.body.appendChild(textArea);
        textArea.select();
        document.execCommand('copy');
        document.body.removeChild(textArea);
    }

    // Helper to show toast notification
    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }

    // Handlers for input changes
    handleCountryChange(event) {
        this.billingCountryCode = event.detail.value;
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


    // Define update configuration mapping for Opportunities
    updateConfig = {
        OWNER: {
            method: opportunityOwnersUpdate,
            expectedUrlField: 'ExpectedOwnerUrl',
            currentUrlField: 'OwnerUrl',
            fieldName: 'Owner',
            successMessage: 'Owner updated successfully'
        },
        SA: {
            method: opportunitySAUpdate,
            expectedUrlField: 'ExpectedSAUrl',
            currentUrlField: 'SAUrl',
            fieldName: 'SA',
            successMessage: 'SA updated successfully'
        },
        ISR: {
            method: opportunityADRsUpdate,
            expectedUrlField: 'ExpectedADRUrl',
            currentUrlField: 'ADRUrl',
            fieldName: 'ISR',
            successMessage: 'ISR updated successfully'
        },
        AE: {
            method: opportunityAEsUpdate,
            expectedUrlField: 'ExpectedAEUrl',
            currentUrlField: 'OwnerUrl',
            fieldName: 'AE',
            successMessage: 'AE updated successfully'
        },
        // For Non-MSP Owner updates
        OWNER_NON_MSP: {
            method: opportunityOwnersUpdate,
            expectedUrlField: 'ExpectedAEUrl',
            currentUrlField: 'OwnerUrl',
            fieldName: 'Owner',
            successMessage: 'Owner updated successfully'
        },
        // For Non-MSP ISR updates (using CAM fields)
        CAM_NON_MSP: {
            method: opportunityADRsUpdate,
            expectedUrlField: 'ExpectedADRUrl',
            currentUrlField: 'ADRUrl',
            fieldName: 'ISR',
            successMessage: 'ISR updated successfully'
        },
        OWNER_JAPAN: {
            method: opportunityOwnersUpdate,
            expectedUrlField: 'ExpectedAEUrl',
            currentUrlField: 'OwnerUrl',
            fieldName: 'Owner',
            successMessage: 'Owner updated successfully'
        },
    };

    /**
     * Generic method to handle bulk updates
     */
    handleBulkUpdate(selectedRows, updateType, showConfirmation = true) {
        if (selectedRows.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }

        if (showConfirmation) {
            this.pendingUpdate = { selectedRows, updateType };
            this.popupMessage = `Are you sure you want to update ${updateType.replace('_', ' ')} for the selected records?`;
            this.showConfirmPopup = true;
            return;
        }

        //this.performUpdate(selectedRows, updateType);
    }

    /**
     * Perform the actual update operation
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
                this.isBulkUpdateDisabledNonMSP = true;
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
        this.selectedNonMSPRowsDisplay = [];
        this.selectedRowsNonMSP = [];
        this.isBulkUpdateDisabledNonMSP = true;
        this.selectedJapanRowsDisplay = [];
        this.selectedRowsJapan = [];
        this.isBulkUpdateDisabledJapan = true;
        this.isLoading = false;
        this.showConfirmPopup = false;
    }

    // MSP Table Update Handlers
    handleBulkUpdateOwner() {
        this.handleBulkUpdate(this.selectedMSPRows, 'OWNER');
    }

    // Non-MSP Table Update Handlers
    handleBulkUpdateAENonMSP() {
        this.handleBulkUpdate(this.selectedRowsNonMSP, 'AE');
    }

    handleBulkUpdateSANonMSP() {
        this.handleBulkUpdate(this.selectedRowsNonMSP, 'SA', true); // Show confirmation
    }

    handleBulkUpdateOwnerNonMSP() {
        this.handleBulkUpdate(this.selectedRowsNonMSP, 'OWNER_NON_MSP');
    }

    handleBulkUpdateCAMNonMSP() {
        this.handleBulkUpdate(this.selectedRowsNonMSP, 'CAM_NON_MSP');
    }

    // Japan Table Update Handlers
    handleBulkUpdateJapanOwner() {
        this.handleBulkUpdate(this.selectedRowsJapan, 'OWNER_JAPAN');
    }

    handleBulkUpdateJapanSA() {
        this.handleBulkUpdate(this.selectedRowsJapan, 'SA');
    }

    // Confirmation Dialog Handlers
    handleConfirm() {
        this.showConfirmPopup = false;
        if (this.pendingUpdate) {
            this.performUpdate(this.pendingUpdate.selectedRows, this.pendingUpdate.updateType);
            this.pendingUpdate = null;
        }
    }

    handleCancel() {
        this.showConfirmPopup = false;
        this.pendingUpdate = null;
    }

    // Row selection handlers
    handleMSPRowSelection(event) {
        const selectedRows = event.detail.selectedRows;
        this.selectedMSPRowsDisplay = selectedRows.map(row => row.Id);
        this.selectedMSPRows = selectedRows;
        this.isBulkUpdateDisabled = this.selectedMSPRows.length === 0;
    }

    handleRowSelectionNonMSP(event) {
        const selectedRows = event.detail.selectedRows;
        this.selectedNonMSPRowsDisplay = selectedRows.map(row => row.Id);
        this.selectedRowsNonMSP = selectedRows;
        this.isBulkUpdateDisabledNonMSP = this.selectedRowsNonMSP.length === 0;
    }

    handleJapanRowSelection(event) {
        const selectedRows = event.detail.selectedRows;
        this.selectedJapanRowsDisplay = selectedRows.map(row => row.Id);
        this.selectedRowsJapan = selectedRows;
        this.isBulkUpdateDisabledJapan = this.selectedRowsJapan.length === 0;
    }

    // CSV Export functionality
    exportMSPToCSV() {
        this.downloadCSVFile(this.mismatchedMSPAccounts, this.mspColumns, 'MSP_Opportunities_Mismatched');
    }

    exportNonMSPToCSV() {
        this.downloadCSVFile(this.mismatchedNonMSPAccounts, this.nonMSPColumns, 'Non_MSP_Opportunities_Mismatched');
    }

    exportJapanToCSV() {
        this.downloadCSVFile(this.mismatchedJapanAccounts, this.japanColumns, 'Japan_Opportunities_Mismatched');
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

    handleOnchangeCAM(event){
        this.selectedCAM = event.detail.recordId;
    }

    handleOnchangeOwner(event){
        this.selectedOwner = event.detail.recordId;
    }
}