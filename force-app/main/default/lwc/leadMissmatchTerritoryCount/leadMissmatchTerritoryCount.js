import { LightningElement, track, wire } from 'lwc';
import searchMismatchedLeads from '@salesforce/apex/AccountStateCompareController.searchMismatchedLeads';
import getLeadSourcePicklistValues from '@salesforce/apex/AccountStateCompareController.getLeadSourcePicklistValues';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import getJobStatus from '@salesforce/apex/AccountStateCompareController.getJobStatus';
import leadOwnersUpdate from '@salesforce/apex/AccountStateCompareController.updateLeadOwners';
import leadSAUpdate from '@salesforce/apex/AccountStateCompareController.updateLeadSA';
import leadADRsUpdate from '@salesforce/apex/AccountStateCompareController.updateLeadADR';
import leadAEsUpdate from '@salesforce/apex/AccountStateCompareController.updateLeadAE';



export default class LeadMissmatchTerritoryCount extends NavigationMixin(LightningElement) {
    @track billingCountry = '';
    @track showProcessingMessage = false;
    @track processingMessage = '';
    @track mismatchedMSPAccounts = [];
    @track mismatchedNonMSPAccounts = [];
    @track mismatchedJapanAccounts = [];
    @track isLoading = false;
    @track mismatchCount = 0;
    @track accountTypeOptions = [];
    @track stateSummary = [];
    @track territoryMappings = {};
    @track startDate = '';
    @track endDate = '';
    @track sortByMSP;
    @track sortDirectionMSP;
    @track sortByNonMSP;
    @track sortDirectionNonMSP = 'ASC';
    @track sortByJapan;
    @track sortDirectionJapan;
    @track isActiveUsersOnly = false;
    @track selectedLeadSource = '';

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
        { label: 'Total Leads', fieldName: 'TotalAccounts', type: 'number' },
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
        { label: 'Billing State', fieldName: 'State', type: 'text' },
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
        { label: 'Billing State', fieldName: 'State', type: 'text' },
        {
            label: 'Current AE',
            fieldName: 'AEUrl',
            type: 'url',
            typeAttributes: {
                label: { fieldName: 'AE_Name__c' },
                target: '_blank'
            }
        },
        {
            label: 'Expected AE',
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
            label: 'Current Owner',
            fieldName: 'ADRUrl',
            type: 'url',
            typeAttributes: {
                label: { fieldName: 'OwnerName' },
                target: '_blank'
            }
        },
        {
            label: 'Expected Owner',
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
            label: 'Current ISR',
            fieldName: 'CurrentADRNameUrl',
            type: 'url',
            typeAttributes: {
                label: { fieldName: 'ADR_Name__c' },
                target: '_blank'
            }
        },
        {
            label: 'Expected ISR',
            fieldName: 'ExpectedADRUrl',
            type: 'url',
            typeAttributes: {
                label: { fieldName: 'ExpectedADR' },
                target: '_blank'
            },
            cellAttributes: {
                iconName: { fieldName: 'isrIconName' },
                iconPosition: 'right',
                style: { fieldName: 'isrIconStyle' }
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
            sortable: true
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
        { label: 'United States', value: 'United States' },
        { label: 'Saudi Arabia', value: 'Saudi Arabia' },
        { label: 'Japan', value: 'Japan' }
    ];

    // Lead Source options - will be populated by wire service
    @track leadSourceOptions = [];

    // Wire service to get LeadSource picklist values
    @wire(getLeadSourcePicklistValues)
    wiredLeadSourceOptions({ error, data }) {
        if (data) {
            this.leadSourceOptions = data;
        } else if (error) {
            console.error('Error loading LeadSource picklist values:', error);
            
        }
    }

    handleActiveUsersChange(event) {
        this.isActiveUsersOnly = event.target.checked;
    }

    handleStartDateChange(event) {
        this.startDate = event.target.value;
    }

    handleEndDateChange(event) {
        this.endDate = event.target.value;
    }

    // Getter to show the Partner Registered accounts table only if there are Partner Registered accounts
    get showMSPTable() {
        // Only show if Partner Registered is selected
        return this.selectedLeadSource === 'Partner Registered' && this.mismatchedMSPAccounts && this.mismatchedMSPAccounts.length > 0;
    }

    // Getter to show the Non-Partner Registered accounts table only if there are Non-Partner Registered accounts
    get showNonMSPTable() {
        // Only show if Non-Partner Registered is selected
        return this.selectedLeadSource === 'Non-Partner Registered' && this.mismatchedNonMSPAccounts && this.mismatchedNonMSPAccounts.length > 0;
    }

    handleSearch() {
        if (!this.billingCountry) {
            this.showToast('Error', 'Billing Country is required', 'error');
            return;
        }
        if (this.billingCountry == 'United States' && !this.selectedLeadSource) {
            this.showToast('Error', 'Lead Source is required', 'error');
            return;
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

        this.isLoading = true;

        // Call Apex method to search mismatched accounts
        searchMismatchedLeads({
            billingCountry: country,
            startDate: this.startDate,
            endDate: this.endDate,
            onlyActiveUsers: this.isActiveUsersOnly,
            leadSource: this.selectedLeadSource, 
            selectedAE: this.selectedAE,
            selectedSA: this.selectedSA,
            selectedISR: this.selectedISR,
            selectedOwner: this.selectedOwner
        })
            .then(result => {
                //console.log('result.territoryMappings---====----===='+JSON.stringify(result.territoryMappings));
                this.mismatchCount = result.mismatchCount || 0;
                this.stateSummary = result.stateSummary || [];
                this.territoryMappings = result.territoryMappings || {};

                // Expected owners based on context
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
                        return '/' + result.userIdMap[userName].Id;
                    }
                    // If no ID is found for the user, use the fallback
                    return '/one/one.app#/sObject/User/home';
                };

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

                    // Replace this section in handleSearch method where Japan accounts are processed
                    if (country === 'Japan') {
                        // Get the Japan territory mapping directly - fix this line
                        const japanMapping = this.territoryMappings['Japan'] || { AE: '', SA: '', ADR: '' };

                        // Get the expected AE and SA names
                        const expectedAEName = japanMapping.AE || '';
                        const expectedSAName = japanMapping.SA || '';

                        this.mismatchedJapanAccounts = processedAccounts.map(acc => {
                            return {
                                ...acc,
                                OwnerUrl: acc.OwnerId ? '/' + acc.OwnerId : null,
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


                        // Clear other account arrays when displaying Japan accounts
                        this.mismatchedMSPAccounts = [];
                        this.mismatchedNonMSPAccounts = [];
                    } else if (country === 'Saudi Arabia') {
                        // For Saudi Arabia, all accounts are displayed with expected owner = Vivek Khemani
                        this.mismatchedMSPAccounts = processedAccounts.map(acc => {
                            return {
                                ...acc,
                                ExpectedAE: expectedSaudiOwner,
                                ExpectedAEUrl: getUserUrl(expectedSaudiOwner),
                                aeIconName: acc.Owner?.Name !== expectedSaudiOwner ? 'utility:warning' : '',
                                aeIconStyle: acc.Owner?.Name !== expectedSaudiOwner ? 'background-color: #ffcccb;' : ''
                            };
                        });
                        this.mismatchedNonMSPAccounts = [];
                    } else {
                        // For United States, separate Partner Registered and Non-Partner Registered accounts
                        this.mismatchedMSPAccounts = processedAccounts
                            .filter(acc => acc.LeadSource === 'Partner Registered')
                            .map(acc => {
                                // Get expected representatives based on state from territory mappings
                                let expectedReps;

                                // Special handling for CA based on Zip_Code_Split__c
                                if (acc.State === 'CA' && acc.Zip_Code_Split__c) {
                                    if (acc.Zip_Code_Split__c === 'Northern California') {
                                        expectedReps = this.territoryMappings['Northern California'] || { AE: '', SA: '', ADR: '' };
                                    } else {
                                        expectedReps = this.territoryMappings['Southern California'] || { AE: '', SA: '', ADR: '' };
                                    }
                                }
                                // Special handling for NJ based on zip code
                                else if (acc.State === 'NJ' && acc.PostalCode) {
                                    if (acc.PostalCode.startsWith('070') ||
                                        acc.PostalCode.startsWith('071') ||
                                        acc.PostalCode.startsWith('072')) {
                                        expectedReps = this.territoryMappings['NJ 1'] || { AE: '', SA: '', ADR: '' };
                                    } else {
                                        expectedReps = this.territoryMappings['NJ 2'] || { AE: '', SA: '', ADR: '' };
                                    }
                                } else {
                                    expectedReps = this.territoryMappings[acc.State] || { AE: '', SA: '', ADR: '' };
                                }

                                return {
                                    ...acc,
                                    SAUrl: acc.SA__c ? '/' + acc.SA__c : null,
                                    ADRUrl: acc.ADR__c ? '/' + acc.ADR__c : null,
                                    ExpectedAE: expectedReps.AE || '',
                                    ExpectedAEUrl: expectedReps.AE ? getUserUrl(expectedReps.AE) : null,
                                    ExpectedSA: expectedReps.SA || '',
                                    ExpectedSAUrl: expectedReps.SA ? getUserUrl(expectedReps.SA) : null,
                                    ExpectedADR: expectedReps.ADR || '',
                                    ExpectedADRUrl: expectedReps.ADR ? getUserUrl(expectedReps.ADR) : null,
                                    aeIconName: (acc.Owner?.Name !== expectedReps.AE && expectedReps.AE) ? 'utility:warning' : '',
                                    saIconName: (acc.SA_Name__c !== expectedReps.SA && expectedReps.SA) ? 'utility:warning' : '',
                                    adrIconName: (acc.ADR_Name__c !== expectedReps.ADR && expectedReps.ADR) ? 'utility:warning' : '',
                                    aeIconStyle: (acc.Owner?.Name !== expectedReps.AE && expectedReps.AE) ? 'background-color: #ffcccb;' : '',
                                    saIconStyle: (acc.SA_Name__c !== expectedReps.SA && expectedReps.SA) ? 'background-color: #ffcccb;' : '',
                                    adrIconStyle: (acc.ADR_Name__c !== expectedReps.ADR && expectedReps.ADR) ? 'background-color: #ffcccb;' : ''
                                };
                            });

                        // Process Non-Partner Registered accounts using territory mappings from Apex
                        this.mismatchedNonMSPAccounts = processedAccounts
                            .filter(acc => acc.LeadSource !== 'Partner Registered')
                            .filter(acc => {
                                // Get expected representatives based on state from territory mappings
                                let expectedReps;

                                // Special handling for CA based on Zip_Code_Split__c
                                if (acc.State === 'CA' && acc.Zip_Code_Split__c) {
                                    if (acc.Zip_Code_Split__c === 'Northern California') {
                                        expectedReps = this.territoryMappings['Northern California'] || { AE: '', SA: '', ADR: '' };
                                    } else {
                                        expectedReps = this.territoryMappings['Southern California'] || { AE: '', SA: '', ADR: '' };
                                    }
                                }
                                // Special handling for NJ based on zip code
                                else if (acc.State === 'NJ' && acc.PostalCode) {
                                    if (acc.PostalCode.startsWith('070') ||
                                        acc.PostalCode.startsWith('071') ||
                                        acc.PostalCode.startsWith('072')) {
                                        expectedReps = this.territoryMappings['NJ 1'] || { AE: '', SA: '', ADR: '' };
                                    } else {
                                        expectedReps = this.territoryMappings['NJ 2'] || { AE: '', SA: '', ADR: '' };
                                    }
                                } else {
                                    expectedReps = this.territoryMappings[acc.State] || { AE: '', SA: '', ADR: '' };
                                }

                                // Check for mismatches
                                const aeMismatch = expectedReps.AE && acc.AE_Name__c !== expectedReps.AE;
                                const saMismatch = expectedReps.SA && acc.SA_Name__c !== expectedReps.SA;
                                const adrMismatch = expectedReps.ADR && acc.OwnerName !== expectedReps.ADR;

                                // Only include leads with at least one mismatch
                                return aeMismatch || saMismatch || adrMismatch;
                            })
                            .map(acc => {
                                // Get expected representatives based on state from territory mappings
                                let expectedReps;

                                // Special handling for CA based on Zip_Code_Split__c
                                if (acc.State === 'CA' && acc.Zip_Code_Split__c) {
                                    if (acc.Zip_Code_Split__c === 'Northern California') {
                                        expectedReps = this.territoryMappings['Northern California'] || { AE: '', SA: '', ADR: '' };
                                    } else {
                                        expectedReps = this.territoryMappings['Southern California'] || { AE: '', SA: '', ADR: '' };
                                    }
                                }
                                // Special handling for NJ based on zip code
                                else if (acc.State === 'NJ' && acc.PostalCode) {
                                    if (acc.PostalCode.startsWith('070') ||
                                        acc.PostalCode.startsWith('071') ||
                                        acc.PostalCode.startsWith('072')) {
                                        expectedReps = this.territoryMappings['NJ 1'] || { AE: '', SA: '', ADR: '' };
                                    } else {
                                        expectedReps = this.territoryMappings['NJ 2'] || { AE: '', SA: '', ADR: '' };
                                    }
                                } else {
                                    expectedReps = this.territoryMappings[acc.State] || { AE: '', SA: '', ADR: '' };
                                }
                                //console.log(acc.Owner.Name + '===acc.Owner.Name====');
                                return {
                                    ...acc,
                                    SAUrl: acc.SA__c ? '/' + acc.SA__c : null,
                                    ADRUrl: acc.OwnerId ? '/' + acc.OwnerId : null,
                                    AEUrl: acc.AE__c ? '/' + acc.AE__c : null,
                                    CurrentADRNameUrl: acc.ADR__c ? '/' + acc.ADR__c : null, // Add this line
                                    ExpectedAE: expectedReps.AE || '',
                                    ExpectedAEUrl: expectedReps.AE ? getUserUrl(expectedReps.AE) : null,
                                    ExpectedSA: expectedReps.SA || '',
                                    ExpectedSAUrl: expectedReps.SA ? getUserUrl(expectedReps.SA) : null,
                                    ExpectedADR: expectedReps.ADR || '',
                                    ExpectedADRUrl: expectedReps.ADR ? getUserUrl(expectedReps.ADR) : null,
                                    aeIconName: (acc.AE_Name__c !== expectedReps.AE && expectedReps.AE) ? 'utility:warning' : '',
                                    saIconName: (acc.SA_Name__c !== expectedReps.SA && expectedReps.SA) ? 'utility:warning' : '',
                                    adrIconName: (acc.Owner?.Name !== expectedReps.ADR && expectedReps.ADR) ? 'utility:warning' : '',
                                    isrIconName: (acc.Owner?.Name !== expectedReps.ADR && expectedReps.ADR) ? 'utility:warning' : '',
                                    aeIconStyle: (acc.AE_Name__c !== expectedReps.AE && expectedReps.AE) ? 'background-color: #ffcccb;' : '',
                                    saIconStyle: (acc.SA_Name__c !== expectedReps.SA && expectedReps.SA) ? 'background-color: #ffcccb;' : '',
                                    adrIconStyle: (acc.Owner?.Name !== expectedReps.ADR && expectedReps.ADR) ? 'background-color: #ffcccb;' : '',
                                    isrIconStyle: (acc.ADR_Name__c !== expectedReps.ADR && expectedReps.ADR) ? 'background-color: #ffcccb;' : ''
                                };
                            });
                    }

                    this.showToast('Success', `Found ${this.mismatchCount} mismatched leads`, 'success');
                } else {
                    this.mismatchedMSPAccounts = [];
                    this.mismatchedNonMSPAccounts = [];
                    this.mismatchedJapanAccounts = [];
                    this.showToast('Info', 'No mismatched leads found with the given criteria', 'info');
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
        this.billingCountry = event.detail.value;
    }

    handleLeadSourceChange(event) {
        this.selectedLeadSource = event.target.value;
    }

    // Add this getter to your component class
    get showJapanTable() {
        return this.mismatchedJapanAccounts && this.mismatchedJapanAccounts.length > 0;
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
    /*
    handleMSPRowSelection(event) {
        const selectedRows = event.detail.selectedRows;
        //
        this.selectedMSPRowsDisplay = selectedRows.map(row => row.Id);
        this.selectedMSPRows = selectedRows;
        this.isBulkUpdateDisabled = this.selectedMSPRows.length === 0;
    }

    handleBulkUpdateOwner() {
        if (this.selectedMSPRows.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }
        this.updateOwnerLead(this.selectedMSPRows);
    }

    updateOwnerLead(selectedRows) {
        const updateData = selectedRows.map(row => ({
            Id: row.Id,
            newId: row.ExpectedAEUrl ? row.ExpectedAEUrl.replace(/^\//, '') : '',
            oldId: row.OwnerUrl ? row.OwnerUrl.replace(/^\//, '') : ''
        })).filter(item => item.newId && item.newId !== item.oldId); // Only include rows with expected owner
        console.log(JSON.stringify(updateData) + '===updateDataOWNER====');
        if (updateData.length === 0) {
            this.showToast('Warning', 'No selected records have an expected owner defined', 'warning');
            return;
        }
        
        this.isLoading = true;
        const updateDataJson = JSON.stringify(updateData);
        leadOwnersUpdate({ updateDataJson: updateDataJson })
            .then(result => {
                console.log('Update result:', result);
                // Show success message
                this.showToast('Success', result, 'success');
                // Refresh your data if needed
                this.handleSearch();
                this.setVariablesAfterProcess();
            })
            .catch(error => {
                this.setVariablesAfterProcess();
                console.error('Error updating leads:', error);
                this.showToast('Error', error.body.message, 'error');
                
            });
    }

    updateOwnerLeadforNonPartnerRegistered(selectedRows) {
        const updateData = selectedRows.map(row => ({
            Id: row.Id,
            newId: row.ExpectedADRUrl ? row.ExpectedADRUrl.replace(/^\//, '') : '',
            oldId: row.ADRUrl ? row.ADRUrl.replace(/^\//, '') : ''
        })).filter(item => item.newId && item.newId !== item.oldId); // Only include rows with expected owner
        console.log(JSON.stringify(updateData) + '===updateDataOWNER====');
        if (updateData.length === 0) {
            this.showToast('Warning', 'No selected records have an expected owner defined', 'warning');
            return;
        }
        
        this.isLoading = true;
        const updateDataJson = JSON.stringify(updateData);
        leadOwnersUpdate({ updateDataJson: updateDataJson })
            .then(result => {
                console.log('Update result:', result);
                // Show success message
                this.showToast('Success', result, 'success');
                // Refresh your data if needed
                this.handleSearch();
                this.setVariablesAfterProcess();
            })
            .catch(error => {
                this.setVariablesAfterProcess();
                console.error('Error updating leads:', error);
                this.showToast('Error', error.body.message, 'error');
                
            });
    }

    handleBulkUpdateSA() {
        if (this.selectedMSPRows.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }
        this.updateSALead(this.selectedMSPRows);
    }

    updateSALead(selectedRows){

        // Prepare data for bulk update
        const updateData = selectedRows.map(row => ({
            Id: row.Id,
            newId: row.ExpectedSAUrl ? row.ExpectedSAUrl.replace(/^\//, '') : '',
            oldId: row.SAUrl ? row.SAUrl.replace(/^\//, '') : ''
        })).filter(item => item.newId && item.newId !== item.oldId); // Only include rows with expected owner

        if (updateData.length === 0) {
            this.showToast('Warning', 'No selected records have an expected SA defined', 'warning');
            return;
        }
        console.log(JSON.stringify(updateData) + '===updateDataSA====');
        this.isLoading = true;
        const updateDataJson = JSON.stringify(updateData);
        leadSAUpdate({ updateDataJson: updateDataJson })
            .then(result => {
                console.log('Update result:', result);
                // Show success message
                this.showToast('Success', result, 'success');
                // Refresh your data if needed
                this.handleSearch();
                this.setVariablesAfterProcess();
            })
            .catch(error => {
                this.setVariablesAfterProcess();
                console.error('Error updating leads:', error);
                this.showToast('Error', error.body.message, 'error');

            });
    }

    handleBulkUpdateADR() {
        if (this.selectedMSPRows.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }
        this.updateADRLead(this.selectedMSPRows);
    }

    updateADRLead(selectedRows){

        // Prepare data for bulk update
        const updateData = selectedRows.map(row => ({
            Id: row.Id,
            newId: row.ExpectedADRUrl ? row.ExpectedADRUrl.replace(/^\//, '') : '',
            oldId: row.ADRUrl ? row.ADRUrl.replace(/^\//, '') : ''
        })).filter(item => item.newId && item.newId !== item.oldId); // Only include rows with expected owner

        if (updateData.length === 0) {
            this.showToast('Warning', 'No selected records have an expected ADR defined', 'warning');
            return;
        }
        console.log(JSON.stringify(updateData) + '===updateDataSA====');
        this.isLoading = true;
        const updateDataJson = JSON.stringify(updateData);
        leadADRsUpdate({ updateDataJson: updateDataJson })
            .then(result => {
                console.log('Update result:', result);
                // Show success message
                this.showToast('Success', result, 'success');
                // Refresh your data if needed
                this.handleSearch();
                this.setVariablesAfterProcess();
            })
            .catch(error => {
                this.setVariablesAfterProcess();
                console.error('Error updating leads:', error);
                this.showToast('Error', error.body.message, 'error');
            });
    }

    updateAELead(selectedRows){
        // Prepare data for bulk update
        const updateData = selectedRows.map(row => ({
            Id: row.Id,
            newId: row.ExpectedAEUrl ? row.ExpectedAEUrl.replace(/^\//, '') : '',
            oldId: row.AEUrl ? row.AEUrl.replace(/^\//, '') : ''
        })).filter(item => item.newId && item.newId !== item.oldId); // Only include rows with expected owner

        if (updateData.length === 0) {
            this.showToast('Warning', 'No selected records have an expected AE defined', 'warning');
            return;
        }
        console.log(JSON.stringify(updateData) + '===updateDataAE====');
        this.isLoading = true;
        const updateDataJson = JSON.stringify(updateData);
        leadAEsUpdate({ updateDataJson: updateDataJson })
            .then(result => {
                console.log('Update result:', result);
                // Show success message
                this.showToast('Success', result, 'success');
                // Refresh your data if needed
                this.handleSearch();
                this.setVariablesAfterProcess();
            })
            .catch(error => {
                this.setVariablesAfterProcess();
                console.error('Error updating leads:', error);
                this.showToast('Error', error.body.message, 'error');
            });
    }

    exportPRToCSV() {

        this.downloadCSVFile(this.mismatchedMSPAccounts, this.mspColumns, 'Partner_Registered_Mismatched_Leads');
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



    handleRowSelectionNonPR(event) {
        const selectedRows = event.detail.selectedRows;
        this.selectedNonPRRowsDisplay = selectedRows.map(row => row.Id);
        this.selectedRowsNonPR = selectedRows;
        this.isBulkUpdateDisabledNonPR = this.selectedRowsNonPR.length === 0;
    }

    exportNonPRToCSV() {
        this.downloadCSVFile(this.mismatchedNonMSPAccounts, this.nonMSPColumns, 'Non_Partner_Mismatched_Leads');
    }

    handleBulkUpdateOwnerNonPR() {
        if (this.selectedRowsNonPR.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }
        this.updateOwnerLeadforNonPartnerRegistered(this.selectedRowsNonPR);
    }

    handleBulkUpdateADRNonPR(){
        if (this.selectedRowsNonPR.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }
        this.updateADRLead(this.selectedRowsNonPR);
    }

    handleBulkUpdateSANonPR(){
        if (this.selectedRowsNonPR.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }

        this.popupMessage = 'Are you sure you want to update SA for the selected records?';
        this.showConfirmPopup = true;
        //this.updateSALead(this.selectedRowsNonPR);
    }

    handleBulkUpdateAENonPR(){
        if (this.selectedRowsNonPR.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }
        this.updateAELead(this.selectedRowsNonPR);
    }

    handleJapanRowSelection(event){
        const selectedRows = event.detail.selectedRows;
        this.selectedJapanRowsDisplay = selectedRows.map(row => row.Id);
        this.selectedRowsJapan = selectedRows;
        this.isBulkUpdateDisabledJapan = this.selectedRowsJapan.length === 0;
    }

    handleBulkUpdateJapanOwner() {
        if (this.selectedRowsJapan.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }
        this.updateOwnerLead(this.selectedRowsJapan);
    }

    handleBulkUpdateJapanSA(){
        if (this.selectedRowsJapan.length === 0) {
            this.showToast('Warning', 'Please select at least one record', 'warning');
            return;
        }
        this.updateSALead(this.selectedRowsJapan);
    }

    setVariablesAfterProcess(){
        this.selectedMSPRows = [];
        this.selectedMSPRowsDisplay = [];
        this.isBulkUpdateDisabled = true;
        this.selectedNonPRRowsDisplay = [];
        this.selectedRowsNonPR = [];
        this.isBulkUpdateDisabledNonPR = true;
        this.selectedJapanRowsDisplay = [];
        this.selectedRowsJapan = [];
        this.isBulkUpdateDisabledJapan = true;
        this.showConfirmPopup = false;
    }

    handleConfirmSA() {
        this.showConfirmPopup = false;
        this.updateSALead(this.selectedRowsNonPR);
    }

    handleCancelSA() {
        this.showConfirmPopup = false;
    }*/

        // Define update configuration mapping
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
            expectedUrlField: 'ExpectedADRUrl',
            currentUrlField: 'ADRUrl',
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
    handleBulkUpdateOwnerNonPR() {
        this.handleBulkUpdate(this.selectedRowsNonPR, 'OWNER_NON_PR');
    }

    handleBulkUpdateADRNonPR() {
        this.handleBulkUpdate(this.selectedRowsNonPR, 'ISR_NON_PR');
    }

    handleBulkUpdateSANonPR() {
        this.handleBulkUpdate(this.selectedRowsNonPR, 'SA', true); // Show confirmation
    }

    handleBulkUpdateAENonPR() {
        this.handleBulkUpdate(this.selectedRowsNonPR, 'AE');
    }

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
                fileName: 'Partner_Registered_Mismatched_Leads'
            },
            NON_MSP: {
                data: this.mismatchedNonMSPAccounts,
                columns: this.nonMSPColumns,
                fileName: 'Non_Partner_Mismatched_Leads'
            },
            JAPAN: {
                data: this.mismatchedJapanAccounts,
                columns: this.japanColumns,
                fileName: 'Japan_Mismatched_Leads'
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

    get showMSPTable() {
        // Only show if Partner Registered is selected
        return this.selectedLeadSource === 'Partner Registered' && this.mismatchedMSPAccounts && this.mismatchedMSPAccounts.length > 0;
    }

    get showNonMSPTable() {
        // Only show if a non-empty, non-Partner Registered value is selected
        return this.selectedLeadSource && this.selectedLeadSource !== 'Partner Registered' && this.mismatchedNonMSPAccounts && this.mismatchedNonMSPAccounts.length > 0;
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