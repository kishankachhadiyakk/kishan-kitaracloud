import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import getFieldSetFields from '@salesforce/apex/AccountCreateOpportunityCtrl.getFieldSetFields';
import createNewOpportunity from '@salesforce/apex/AccountCreateOpportunityCtrl.createOpportunity';
import getPicklistValues from '@salesforce/apex/AccountCreateOpportunityCtrl.getPicklistValues';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import getFieldsApiName from '@salesforce/apex/AccountCreateOpportunityCtrl.retriveFieldsApiName';
import getNewCreatedRecord from '@salesforce/apex/AccountCreateOpportunityCtrl.retrieveNewCreatedRecord';
import currentUserAllowedToSeePOC from '@salesforce/apex/AccountCreateOpportunityCtrl.isCurrentUserAllowedToSeePOC';
import currentUserAllowedforTypeDowngrade from '@salesforce/apex/AccountCreateOpportunityCtrl.isCurrentUserAllowedToSeeDowngrade';
import OpportunityLabel from '@salesforce/label/c.Opportunity_Field_Set_Name';

export default class AccountCreateOpportunity extends NavigationMixin(LightningElement) {
    @api recordId;
    @api fieldSetName;
    @track fields = [];
    @track error;
    wireRecordId;
    loading;
    createRecord = false;
    @track newRecApiName;
    @track newRecLabel;
    @track newRecordFieldApiName;
    @track newCreatedlookupRecord;
    @track newRecordFields = [];
    Opportunity_Label = OpportunityLabel;
    @track isPOCVisible;
    @track isDowngradeVisible;


    connectedCallback() {
        
        this.recordId = this.wireRecordId;
        const style = document.createElement('style');
        style.innerHTML = `
            .slds-modal__container {
                max-width: 90% !important;
                width: 90% !important;
            }
        `;
        document.head.appendChild(style);
        if (this.recordId) {
            this.loading = true;
            this.checkUserProfile();
        }

    }

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            //it gets executed before the connected callback and avilable to use
            this.wireRecordId = currentPageReference.state.recordId;
        }
    }

    checkUserProfile(){
        Promise.all([
        currentUserAllowedToSeePOC(),
        currentUserAllowedforTypeDowngrade()
    ])
        .then(([pocResult, downgradeResult]) => {
            this.isPOCVisible = pocResult;
            this.isDowngradeVisible = downgradeResult;
            this.fetchFields();
        })
        .catch(error => {
            console.error('Error checking user profile:', error);
            this.isPOCVisible = false;
            this.isDowngradeVisible = false;
            this.fetchFields();
        });
    }

    fetchFields() {
        getFieldSetFields({ fieldSetName: this.Opportunity_Label, recordId: this.recordId })
            .then(result => {
                // Process fields and fetch picklist options
                const fieldsWithFlags = result
                    // .filter(field => {

                    //     if (field.type === 'BOOLEAN' && field.value === 'false') {
                    //         field.value = null;
                    //     }

                    //     // For other field types, return true if value is falsy (null, undefined, empty string, etc.)
                    //     return !field.value;
                    // }) // Only include fields with blank values
                    .map(field => ({
                        ...field,
                        value: field.apiName === 'StageName' ? 'Qualifying' : field.value,
                        isDisabled: field.apiName === 'StageName',
                        hasLookupFilter: field.apiName === 'New_Business_Opportunity__c' || field.apiName === 'Pricebook2Id',
                        isAccountField: field.apiName === 'AccountId',
                        isTextField: field.type === 'STRING' || field.type === 'TEXTAREA',
                        isPicklistField: field.type === 'PICKLIST',
                        isLookupField: field.type === 'REFERENCE' && field.apiName !== 'AccountId' && field.apiName !== 'New_Business_Opportunity__c' && field.apiName !== 'Partner_Account__c',
                        isNumberField: field.type === 'DOUBLE',
                        isCheckboxField: field.type === 'BOOLEAN',
                        isDateField: field.type === 'DATE' && field.apiName !== 'POC_Date__c',
                        isRequired: field.required,
                        iconName: this.getIconNameForObject(field.referenceObjectName),
                        picklistOptions: [], // Placeholder for picklist options
                        lookupOptions: []
                    }));

                // Fetch picklist options for picklist fields
                const picklistPromises = fieldsWithFlags
                    .filter(field => field.isPicklistField)
                    .map(field =>
                        getPicklistValues({ objectName: 'Opportunity', fieldName: field.apiName })
                            .then(options => {
                                /*if (field.apiName === 'Type' && !this.isPOCVisible) {
                                    field.picklistOptions = options.filter(option => option.label !== 'POC');
                                } else {
                                    field.picklistOptions = options;
                                }*/
                                if (field.apiName === 'Type') {
                                    field.picklistOptions = options.filter(option => {
                                        if (!this.isPOCVisible && option.label === 'POC') return false;
                                        if (!this.isDowngradeVisible && option.label === 'Downgrade') return false;
                                        return true;
                                        });
                                } else {
                                    field.picklistOptions = options;
                                }

                            })
                            .catch(error => {
                                console.error('Picklist error:', error);
                            })
                    );

                Promise.all(picklistPromises).then(() => {
                    //console.log('fieldsWithFlags======================' + JSON.stringify(fieldsWithFlags));
                    this.fields = fieldsWithFlags;
                    this.recordExist = fieldsWithFlags.length > 0;
                    this.error = null;
                    this.loading = false;
                });

            })
            .catch(error => {
                this.error = error.body.message;
                this.loading = false;
                this.fields = [];
            });

    }

    handleInputChange(event) {
        const { name, checked, type } = event.target;

        // Determine value based on input type
        const value = type === 'checkbox' ? checked : event.target.value;
        let valueundefined = undefined;
        // Update Section 1
        this.fields = this.fields.map((field) => {
            if (name === 'Initiated_By__c' && (value === 'Partner Initiated' || value === 'Joint Initiated')) {
                if (field.apiName === 'Partner_Account__c') {
                    return {
                        ...field,
                        isLookupField: true,
                        isRequired: true,
                    };
                }
            } else if (name === 'Initiated_By__c' && (value !== 'Partner Initiated' || value !== 'Joint Initiated')) {
                if (field.apiName === 'Partner_Account__c') {
                    return {
                        ...field,
                        isLookupField: false,
                        isRequired: false,
                    };
                }
            }

            if (name === 'Type' && (value === 'Change Order' || value === 'Renewal')) {
                if (field.apiName === 'New_Business_Opportunity__c') {
                    return {
                        ...field,
                        isLookupField: true,
                        isRequired: true,
                    };
                }
            } else if (name === 'Type' && (value !== 'Change Order' || value !== 'Renewal')) {
                if (field.apiName === 'New_Business_Opportunity__c') {
                    return {
                        ...field,
                        isLookupField: false,
                        isRequired: false,
                        value: valueundefined,
                    };
                }
            }
            if (name === 'Type' && (value === 'POC')) {
                if (field.apiName === 'POC_Date__c') {
                    return {
                        ...field,
                        isDateField: true,
                        isRequired: true,
                    };
                }
            }else if (name === 'Type' && (value !== 'POC')){
                if (field.apiName === 'POC_Date__c') {
                    return {
                        ...field,
                        isDateField: false,
                        isRequired: false,
                        value: valueundefined,
                    };
                }
            }

            if (field.apiName === name) {
                return {
                    ...field,
                    value,  // Use the determined value
                    isRequired: type === 'checkbox' ? !checked : !value
                };
            }
            return field;
        });

    }

    handleLookupSelection(event) {
        //const selectedValue = event.detail.selectedRecord.Id;
        const fieldName = event.target.dataset.id;

        if (event.detail.selectedRecord != undefined) {
            //if clicked on New Record Create
            if (event.detail.selectedRecord === true) {
                this.loading = true;
                this.fields.forEach(field => {
                    if (field.apiName === fieldName) {
                        this.getLookupObjectFields(field.referenceObjectName);
                        this.newRecApiName = field.referenceObjectName;
                        this.newRecLabel = field.refObjectLabel;
                        this.newRecordFieldApiName = field.apiName;
                    }
                });

                return;
            }
            // if record selected           
            let value = event.detail.selectedRecord.Id;
            this.fields = this.fields.map((field) => {
                if (field.apiName === fieldName) {
                    return { ...field, value, completefield: false }; // Update value and isRequired
                }
                return field;
            });

        } else {
            let value = undefined;
            this.fields = this.fields.map((field) => {
                if (field.apiName === fieldName) {

                    return { ...field, value }; // Update value and isRequired
                }
                return field;
            });
        }

    }


    handleClose() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    handleSave() {
        this.loading = true;

        const allFieldsValid = this.validateFields();

        if (!allFieldsValid) {
            this.loading = false;
            return;
        }

        const fieldValues = this.fields
            .reduce((opp, field) => {
                opp[field.apiName] = field.value;
                return opp;
            }, {});
        console.log('fieldValues====' + JSON.stringify(fieldValues));
        createNewOpportunity({
            fieldValues, recordId: this.recordId
        })
            .then((result) => {
                if (result != null) {
                    this.error = null;
                    this.loading = false;
                    this[NavigationMixin.Navigate]({
                        type: 'standard__recordPage',
                        attributes: {
                            recordId: result,
                            objectApiName: 'Opportunity', // Replace with the API name of your object
                            actionName: 'view'
                        }
                    });
                    //this.handleClose();
                }
            })
            .catch(error => {
                this.loading = false;
                const message = error?.body?.message || 'An unexpected error occurred.';
                //this.error = error.body.message;
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error',
                        message: message,
                        variant: 'error',
                        mode: 'sticky'
                    })
                );
                return;
            });
    }

    getIconNameForObject(objectName) {
        // Map of Salesforce standard object icons
        const objectIcons = {
            'Account': 'standard:account',
            'Contact': 'standard:contact',
            'Opportunity': 'standard:opportunity',
            'Lead': 'standard:lead',
            'Pricebook2': 'standard:price_books',
            // Add more mappings as needed
            'default': 'standard:default'
        };

        // Return the icon for the specific object, or default if not found
        return objectIcons[objectName] || objectIcons['default'];
    }


    validateFields() {
        let isValid = true;
        const requiredFields = this.fields
            .filter(field => field.isRequired);

        requiredFields.forEach(field => {
            let inputElement;
            let isFieldValid = true;

            // Validation for different field types
            if (field.isTextField || field.isNumberField || field.isDateField) {
                inputElement = this.template.querySelector(`lightning-input[data-id="${field.apiName}"]`);
                isFieldValid = inputElement && inputElement.value;
            } else if (field.isPicklistField) {
                inputElement = this.template.querySelector(`lightning-combobox[data-id="${field.apiName}"]`);
                isFieldValid = inputElement && inputElement.value;
            } else if (field.isLookupField) {
                // Custom lookup validation
                inputElement = this.template.querySelector(`c-custom-lookup-lwc[data-id="${field.apiName}"]`);
                isFieldValid = field.value; // Check if value is set during lookup selection
            }

            // Check field validity
            if (!isFieldValid) {
                isValid = false;

                // Trigger validation display
                if (inputElement) {
                    if (inputElement.reportValidity) {
                        inputElement.reportValidity();
                    } else {
                        field.completefield = true;
                        // For custom lookup, you might need a custom method
                        const lookupContainer = inputElement.closest('.lookup-container');
                        if (lookupContainer) {
                            lookupContainer.classList.add('slds-has-error');
                        }
                    }
                }
            }
        });

        // If not all fields are valid, show a toast
        if (!isValid) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Please fill out all required fields.',
                    variant: 'error',
                })
            );
        }

        return isValid;
    }

    handleCreateRecordCancelClick() {
        this.newRecordFields = [];
        this.createRecord = false;
        this.newRecApiName = '';
        this.newRecordFieldApiName = '';
    }

    handleSuccess(event) {
        getNewCreatedRecord({ objectName: this.newRecApiName, recordId: event.detail.id })
            .then((record) => {

                // Access Name if it's part of the fetched fields
                if (record) {
                    let value = event.detail.id;
                    this.fields = this.fields.map((field) => {
                        if (field.apiName === this.newRecordFieldApiName) {
                            this.newCreatedlookupRecord = JSON.parse(JSON.stringify({ "Id": value, "Name": record.Name, "iconName": field.iconName, "sobjectType": field.referenceObjectName, "fieldApiName": field.apiName }));
                            return { ...field, value }; // Update value and isRequired
                        }
                        return field;
                    });
                } else {
                    console.log('Name field is not part of the provided fields.');
                }
            })
            .catch((error) => {
                console.error('Error fetching record details:', error);
            });

        this.newRecordFields = [];
        this.createRecord = false;
        this.loading = false;
    }

    getLookupObjectFields(objectApiName) {
        getFieldsApiName({ objectName: objectApiName }) // Replace 'Contact' with your lookup object
            .then(results => {
                if (results) {
                    this.newRecordFields = results;
                    this.createRecord = true;
                }
                this.loading = false;
            })
            .catch(error => {
                console.log(JSON.stringify(error));
                this.loading = false;
            });
    }

    handleSubmitNewRecord(event) {
        //this.loading = true;
        event.preventDefault();

        // Get all input fields
        const inputFields = this.template.querySelectorAll('lightning-input-field');

        // Check each field
        let isValid = true;
        inputFields.forEach(field => {
            // If field is required and empty
            if (field.required && !field.value) {
                isValid = false;
                field.reportValidity(); // This will show the built-in error message
            }
        });

        if (isValid) {
            //this.loading = true;
            this.template.querySelector('lightning-record-edit-form').submit();
        } else {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Please complete all required fields',
                    variant: 'error',
                })
            );
            this.loading = false;
        }
    }
}