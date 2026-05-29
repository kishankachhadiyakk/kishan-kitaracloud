// contactCreation.js
import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import getFieldSetFields from '@salesforce/apex/ContactCreationController.getFieldSetFields';
import createContact from '@salesforce/apex/ContactCreationController.createContact';
import contactlabel from '@salesforce/label/c.Contact_Field_Set_Name';
import getPicklistValues from '@salesforce/apex/ContactCreationController.getPicklistValues';
import getFieldsApiName from '@salesforce/apex/ContactCreationController.retriveFieldsApiName';
import getNewCreatedRecord from '@salesforce/apex/ContactCreationController.retrieveNewCreatedRecord';
import EMAIL_REGEX from '@salesforce/label/c.EmailValidationRegex';

export default class createnewContact extends NavigationMixin(LightningElement) {
    regex = new RegExp(EMAIL_REGEX, 'i');
    @api recordId;
    @api fieldSetName;
    @api returnurl;
    @track fields = [];
    @track fieldList = [];
    @track contact = {};
    @track error;
    @track loading = false;
    @track showPartnerAccount = false;
    @track showCustomerAccount = false;
    Contact_Label = contactlabel;
    @track newRecApiName;
    @track newRecLabel;
    @track newRecordFieldApiName;
    @track newCreatedlookupRecord;
    @track newRecordFields = [];

    connectedCallback() {
        const style = document.createElement('style');
            style.innerHTML = `
                .slds-modal__container {
                    max-width: 90% !important;
                    width: 90% !important;
                }
            `;
            document.head.appendChild(style);
        this.fetchFields();
    }

    fetchFields() {
        getFieldSetFields({ fieldSetName: this.Contact_Label})
            .then(result => {
                // Process fields and fetch picklist options
                const fieldsWithFlags = result
                .map(field => ({
                    ...field,
                    hasLookupFilter: false,
                    isTextField: field.type === 'STRING' || field.type === 'TEXTAREA',
                    isPicklistField: field.type === 'PICKLIST',
                    isLookupField: field.type === 'REFERENCE' && field.apiName !== 'AccountId' && field.apiName !== 'Partner_Account_ID__c',
                    isNumberField: field.type === 'DOUBLE' || field.type === 'PHONE',
                    isCheckboxField: field.type === 'BOOLEAN',
                    isDateField: field.type === 'DATE',
                    isEmailField: field.type === 'EMAIL',
                    isRequired: field.required,
                    iconName: this.getIconNameForObject(field.referenceObjectName),
                    picklistOptions: [], // Placeholder for picklist options
                    lookupOptions: []
                }));
                // Fetch picklist options for picklist fields
                const picklistPromises = fieldsWithFlags
                    .filter(field => field.isPicklistField)
                    .map(field =>
                        getPicklistValues({ objectName: 'Contact', fieldName: field.apiName })
                            .then(options => {
                                field.picklistOptions = options;
                            })
                            .catch(error => {
                                console.error('Picklist error:', error);
                            })
                    );

                Promise.all(picklistPromises).then(() => {
                    console.log('fieldsWithFlags======================'+JSON.stringify(fieldsWithFlags));
                    this.fields = fieldsWithFlags;
                    this.recordExist = fieldsWithFlags.length > 0;
                    this.error = null;
                    this.loading = false;
                });
                
            })
            .catch(error => {
                this.error = error.body.message;
                console.log('error==='+this.error);
                this.loading = false;
                this.fields = [];
            });
            
    }

    handleClose() {
        if(this.returnurl != undefined){
            const oEvent = new CustomEvent('closechildmodal');
            this.dispatchEvent(oEvent);
        }else{
            //this.dispatchEvent(new CloseActionScreenEvent());
            // Navigate to the Contact List view
            this[NavigationMixin.Navigate]({
                type: 'standard__objectPage',
                attributes: {
                    objectApiName: 'Contact',
                    actionName: 'list'
                }
            });
        }
    }

    handleInputChange(event) {
        const { name, checked, type } = event.target;
        
        // Determine value based on input type
        const value = type === 'checkbox' ? checked : event.target.value;
    if (type === 'email' && typeof value === 'string') {
        let errorMessage = '';

        if (
            value &&
            (
                value.toLowerCase().startsWith('mailto:') ||
                !this.regex.test(value) ||
                !value.includes('@')
            )
        ) {
            errorMessage = 'Enter a valid email address, such as name@email.com.';
        }

        event.target.setCustomValidity(errorMessage);
        event.target.reportValidity();
    }
    
        this.fields = this.fields.map((field) => {
            // Handle Contact Type conditional logic
            if (name === 'Contact_Type__c') {
                // End Customer case
                if (value === 'End Customer') {
                    if (field.apiName === 'AccountId') {
                        return {
                            ...field,
                            isLookupField: true,
                            isRequired: true,
                            value: field.value || null  // Preserve existing value or set null for new record
                        };
                    }
                    if (field.apiName === 'Partner_Account_ID__c') {
                        return {
                            ...field,
                            isLookupField: false,
                            isRequired: false,
                            value: null  // Reset value when hiding field
                        };
                    }
                }
                // Partner Customer case
                else if (value === 'Partner Customer') {
                    if (field.apiName === 'Partner_Account_ID__c') {
                        return {
                            ...field,
                            isLookupField: true,
                            isRequired: true,
                            value: field.value || null  // Preserve existing value or set null for new record
                        };
                    }
                    if (field.apiName === 'AccountId') {
                        return {
                            ...field,
                            isLookupField: false,
                            isRequired: false,
                            value: null  // Reset value when hiding field
                        };
                    }
                }
            }
    
            // Handle the field that triggered the change
            if (field.apiName === name) {
                return {
                    ...field,
                    value,  // Use the determined value
                    isRequired: type === 'checkbox' ? !checked : !value,
                    error: null  // Clear any previous error state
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
                console.log(JSON.stringify(error));
                this.loading = false;
            });  
    }


    handleSave() {
        this.loading = true;
       
        const allFieldsValid = this.validateFields();
        console.log('allFieldsValid==='+allFieldsValid);
        
        if (!allFieldsValid) {
            this.loading = false;
            return;
        }

        const fieldValues = this.fields
        .reduce((opp, field) => {
            opp[field.apiName] = field.value;
            return opp;
        }, {});
        createContact({ fieldValues })
            .then((result) => {
                if(result != null){
                    this.error = null;
                    this.loading = false;
                    
                    if(this.returnurl != undefined){
                        const oEvent = new CustomEvent('childmodalsaveclick',
                            {
                                'detail': { selectedRecord: result }
                            }
                        );
                        this.dispatchEvent(oEvent);
                    }else{
                        this[NavigationMixin.Navigate]({
                        type: 'standard__recordPage',
                        attributes: {
                            recordId: result.Id,
                            objectApiName: 'Contact', // Replace with the API name of your object
                            actionName: 'view'
                        }
                        });
                    }
                    //this.handleClose();
                }
            })
            .catch(error => {
                this.loading = false;
                //this.error = error.body.message;
                const evt = new ShowToastEvent({
                    title: 'Error',
                    message: error.body.message,
                    variant: 'error',
                    mode: 'dismissable'
                });
                this.dispatchEvent(evt);
            });
    }

    validateFields() {
        let isValid = true;
        const requiredFields = this.fields
            .filter(field => field.isRequired);
    
        requiredFields.forEach(field => {
            let inputElement;
            let isFieldValid = true;
    
            // Validation for different field types
            if (field.isTextField || field.isNumberField || field.isDateField || field.isEmailField) {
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
    
        // Also validate non-required email fields that have values
        const emailFields = this.fields.filter(field => field.isEmailField && !field.isRequired && field.value);
        console.log('emailFields'+emailFields);
        emailFields.forEach(field => {
            if (typeof field.value === 'string' && (field.value.toLowerCase().startsWith('mailto:') || !this.regex.test(field.value) || !field.value.includes('@'))) {
                isValid = false;
                const inputElement = this.template.querySelector(`lightning-input[data-id="${field.apiName}"]`);
                if (inputElement && inputElement.setCustomValidity) {
                    inputElement.setCustomValidity('Enter a valid email address, such as name@email.com.');
                    inputElement.reportValidity();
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
                            console.log('newCreatedlookupRecord===='+this.newCreatedlookupRecord);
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

    getIconNameForObject(objectName) {
        // Map of Salesforce standard object icons
        const objectIcons = {
            'Account': 'standard:account',
            'Contact': 'standard:contact',
            'Opportunity': 'standard:opportunity',
            'Lead': 'standard:lead',
            // Add more mappings as needed
            'default': 'standard:default'
        };
    
        // Return the icon for the specific object, or default if not found
        return objectIcons[objectName] || objectIcons['default'];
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

  
    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    handleError(error) {
        console.error('Error:', error);
        this.error = error.body?.message || error.message || 'Unknown error occurred';
        this.showToast('Error', this.error, 'error');
    }
}