import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import getFieldSetFields from '@salesforce/apex/OpportunitySubmitforApprovalCtrl.getFieldSetFields';
import getPicklistValues from '@salesforce/apex/OpportunitySubmitforApprovalCtrl.getPicklistValues';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import getFieldsApiName from '@salesforce/apex/OpportunitySubmitforApprovalCtrl.retriveFieldsApiName';
import OpportunityLabel from '@salesforce/label/c.Opportunity_Submit_for_Approval_Field_Set_Name';
import updateOppty from '@salesforce/apex/OpportunitySubmitforApprovalCtrl.updateOpportunity';
import submitOpportunity from '@salesforce/apex/OpportunitySubmitforApprovalCtrl.oppSubmitforApproval';
import { getRecord } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
//import unlockOpportunity from '@salesforce/apex/OpportunitySubmitforApprovalCtrl.unlockOpportunitytoEdit'
const FIELDS = ['Opportunity.Id', 'Opportunity.ApprovalStatus__c'];



export default class OpportunitySubmitforApproval extends NavigationMixin(LightningElement) {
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
            if(this.recordId){
                this.loading = true;
                this.fetchFields();
                
            }
            
        }
    
        @wire(CurrentPageReference)
        getStateParameters(currentPageReference) {
            if (currentPageReference) {
                //it gets executed before the connected callback and avilable to use
                this.wireRecordId = currentPageReference.state.recordId;
            }
        }


        @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
        wiredOppty(result) {
        this.opptyWireResult = result; // save for refresh
        if (result.data) {
            this.approvalStatus = result.data.fields.ApprovalStatus__c.value;
        }
        }

        fetchFields() {
            getFieldSetFields({ fieldSetName: this.Opportunity_Label, recordId: this.recordId})
                .then(result => {
                    // Process fields and fetch picklist options
                    console.log('===result======='+JSON.stringify(result));
                    const fieldsWithFlags = result
                    .filter(field => {
                        
                        if (field.type === 'BOOLEAN' && field.value === 'false') {
                            field.value = null;
                        }
                        
                        // For other field types, return true if value is falsy (null, undefined, empty string, etc.)
                        return !field.value;
                    }) // Only include fields with blank values
                    .map(field => ({
                        ...field,
                        isDisabled: field.apiName === 'StageName',
                        hasLookupFilter: field.apiName === 'New_Business_Opportunity__c' || field.apiName === 'Pricebook2Id',
                        isTextField: field.type === 'STRING' || field.type === 'TEXTAREA',
                        isPicklistField: field.type === 'PICKLIST',
                        isLookupField: field.type === 'REFERENCE',
                        isNumberField: field.type === 'DOUBLE',
                        isCheckboxField: field.type === 'BOOLEAN',
                        isDateField: field.type === 'DATE',
                        isMultiPicklistField: field.type === 'MULTIPICKLIST',
                        isRequired: field.required,
                        iconName: this.getIconNameForObject(field.referenceObjectName),
                        picklistOptions: [], // Placeholder for picklist options
                        lookupOptions: []
                    }));
    
                    // Fetch picklist options for picklist fields
                    const picklistPromises = fieldsWithFlags
                        .filter(field => field.isPicklistField || field.isMultiPicklistField)
                        .map(field =>
                            getPicklistValues({ objectName: 'Opportunity', fieldName: field.apiName })
                                .then(options => {
                                    field.picklistOptions = options;
                                })
                                .catch(error => {
                                    console.error('Picklist error:', error);
                                })
                        );
    
                    Promise.all(picklistPromises).then(() => {
                        //console.log('fieldsWithFlags======================'+JSON.stringify(fieldsWithFlags));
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
    
            // Update Section 1
            this.fields = this.fields.map((field) => {
                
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
    
            if(event.detail.selectedRecord != undefined){
                //if clicked on New Record Create
                if(event.detail.selectedRecord === true){
                    this.loading = true;
                    this.fields.forEach(field => {
                        if(field.apiName === fieldName){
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
                        return { ...field, value ,completefield: false}; // Update value and isRequired
                    }
                    return field;
                });
    
            }else {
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
            if (!this.recordExist) {
                this.SubmitforApproval();
                return;
            }
           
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
            //console.log('fieldValues===='+JSON.stringify(fieldValues));
            updateOppty({
                fieldValues , recordId: this.recordId
            })
                .then((result) => {
                    if(result != null){
                        this.error = null;
                        this.loading = false;
                        this.SubmitforApproval();
                    }
                })
                .catch(error => {
                    this.loading = false;
                    this.error = error.body.message;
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
                }else if (field.isMultiPicklistField) {
                    inputElement = this.template.querySelector(`lightning-dual-listbox[data-id="${field.apiName}"]`);
                    isFieldValid = inputElement && Array.isArray(inputElement.value) && inputElement.value.length > 0;
                }else if (field.isCheckboxField) {
                    inputElement = this.template.querySelector(`lightning-input[data-id="${field.apiName}"]`);
                    isFieldValid = inputElement && inputElement.checked !== false;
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
    
        handleCreateRecordCancelClick(){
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
                                this.newCreatedlookupRecord = JSON.parse(JSON.stringify({"Id":value,"Name":record.Name,"iconName":field.iconName,"sobjectType":field.referenceObjectName,"fieldApiName":field.apiName}));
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
    
        getLookupObjectFields(objectApiName){
            getFieldsApiName({ objectName: objectApiName}) // Replace 'Contact' with your lookup object
                .then(results => {
                    if(results){
                        this.newRecordFields = results;
                        this.createRecord = true;
                    }
                    this.loading = false;
                })
                .catch(error => {
                    //console.log(JSON.stringify(error));
                    this.loading = false;
                });  
        }
    
        handleSubmitNewRecord(event){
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

        SubmitforApproval(){
            this.loading = true;
            submitOpportunity({ recordId: this.recordId})
            .then(result => {
                if(result){
                    const evt = new ShowToastEvent({
                        title: result.variant === 'success' ? 'Success' : 'Notification',
                        message: result.message,
                        variant: result.variant,
                        mode: 'dismissable'
                    });
                    this.dispatchEvent(evt); 
                }
                refreshApex(this.opptyWireResult);
                //this.unlockRecord();
                this.loading = false;
                this.dispatchEvent(new CloseActionScreenEvent());
            })
            .catch(error => {
                //console.log(JSON.stringify(error));
                this.error = error;
                this.loading = false;
            });
        }

        /*unlockRecord(){
            unlockOpportunity({recordId: this.recordId})
            .then(results => {
                console.log('record unlocked success');
                this.loading = false;
                this.dispatchEvent(new CloseActionScreenEvent());
            })
            .catch(error => {
                console.log(JSON.stringify(error));
               this.error = error;
               
                this.loading = false;
            });
        }*/
}