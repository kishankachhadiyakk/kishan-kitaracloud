import { LightningElement, api, track, wire  } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getRecord, updateRecord } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
import getFieldSetFields from '@salesforce/apex/QuoteFieldSectionController.getquoteFieldSetFields';
import getFieldsApiName from '@salesforce/apex/QuoteSubmitforApprovalCtrl.retriveFieldsApiName';
import getNewCreatedRecord from '@salesforce/apex/QuoteSubmitforApprovalCtrl.retrieveNewCreatedRecord';
import getContactInfo from '@salesforce/apex/ContactUpdateController.getContactInfo';
import contactFieldSetName from '@salesforce/label/c.Contact_FieldSet_For_Popup';
import PARTNER_ADDRESS from '@salesforce/schema/Opportunity.Partner_Address__c';
import PARTNER_ACCOUNT from '@salesforce/schema/Opportunity.Partner_Account__c';
import CHANNEL_MANAGER from '@salesforce/schema/Opportunity.Channel_Manager__c';
import QUOTE_OPPORTUNITY from '@salesforce/schema/SBQQ__Quote__c.SBQQ__Opportunity2__c';

export default class QuotePartnerFieldSection extends LightningElement {
     @api recordId;
    @api isReadOnlyMode = false; 
    @api fieldSetName = 'Partner_quotefields';
    
    @track fields = [];
    @track error;
    @track loading = false;
    @track recordExist = false;
    @track accId;
    
    // Modal states
    @track showMissingContactModal = false;
    @track createNewContact = false;
    @track createRecord = false;
    
    // New record creation
    @track newRecApiName;
    @track newRecordFieldApiName;
    @track newCreatedlookupRecord;
    @track newRecordFields = [];
    @track editMode = false;
    @track openFields = true;
    
    // Contact modal
    @track contactfields = contactFieldSetName;
    @track missingContactInfo = {
        Id: '',
        Name: '',
        Email: '',
        Phone: '',
        fieldApiName: '',
        iconName: ''
    };
    @track opportunityData;
@track opportunityError;

@wire(getRecord, {
    recordId: '$recordId',
    fields: [QUOTE_OPPORTUNITY]
})
quote;

@wire(getRecord, {
    recordId: '$opportunityId',
    fields: [PARTNER_ADDRESS, PARTNER_ACCOUNT, CHANNEL_MANAGER]
})
wiredOpportunity({ error, data }) {
    if (data) {
        this.opportunityData = data;
        this.opportunityError = null;
    } else if (error) {
        this.opportunityError = error;
        this.opportunityData = null;
    }
}

get opportunityId() {
    return this.quote?.data?.fields?.SBQQ__Opportunity2__c?.value;
}

    handleEditClick() {
        this.editMode = true;
        // Store original values for cancel functionality
        this.originalFields = JSON.parse(JSON.stringify(this.fields));
    }

   get iconName() {
        return this.openFields ? 'utility:chevrondown' : 'utility:chevronright';
    }
    
    get arrowClass() {
        // Add any CSS classes for styling the arrow
        return 'toggle-arrow';
    }
    
    toggleSection(event) {
        event.stopPropagation(); // Prevent event bubbling
        this.openFields = !this.openFields;
    }

    
    // Wire to get quote record for account Id
    @wire(getRecord, { recordId: '$recordId', fields: ['SBQQ__Quote__c.SBQQ__Account__c'] })
    quoteRecord({ error, data }) {
        if (data) {
            this.accId = data.fields.SBQQ__Account__c.value;
        } else if (error) {
            console.error('Error loading quote record:', error);
        }
    }
    
    connectedCallback() {
        this.loadFields();
    }
    
    loadFields() {
        this.loading = true;
        
        getFieldSetFields({ fieldSetName: this.fieldSetName, recordId: this.recordId })
            .then((result) => {
                console.log('Fieldset fields result:', JSON.stringify(result));
                
                
                // Process fields and add flags for different field types
                const fieldsWithFlags = result.map(field => ({
                    ...field,
                    hasLookupFilter: this.shouldHaveLookupFilter(field.apiName),
                    isTextField: field.type === 'STRING',
                    isTextareaField: field.type === 'TEXTAREA',
                    isPicklistField: field.type === 'PICKLIST',
                    isLookupField: field.type === 'REFERENCE',
                    isNumberField: field.type === 'DOUBLE' || field.type === 'INTEGER' || field.type === 'CURRENCY' || field.type === 'PERCENT',
                    isCheckboxField: field.type === 'BOOLEAN',
                    isDateField: field.type === 'DATE',
                    isDateTimeField: field.type === 'DATETIME',
                    isRequired: field.required || false,
                    isReadOnly: this.isReadOnlyMode,
                    iconName: this.getIconNameForObject(field.referenceObjectName),
                    picklistOptions: [],
                    completefield: false
                }));
                
                // Handle boolean fields - convert 'false' string to null for display
                fieldsWithFlags.forEach(field => {
                    if (field.type === 'BOOLEAN' && field.value === 'false') {
                        field.value = null;
                    }
                });
                
                // Fetch picklist options for picklist fields
                const picklistPromises = fieldsWithFlags
                    .filter(field => field.isPicklistField)
                    .map(field =>
                        getPicklistValues({ objectName: 'SBQQ__Quote__c', fieldName: field.apiName })
                            .then(options => {
                                field.picklistOptions = options;
                            })
                            .catch(error => {
                                console.error('Picklist error for field ' + field.apiName + ':', error);
                                field.picklistOptions = [];
                            })
                    );
                
                Promise.all(picklistPromises).then(() => {
                    this.fields = fieldsWithFlags;
                    this.recordExist = fieldsWithFlags.length > 0;
                    this.error = null;
                    this.loading = false;
                });
            })
            .catch((error) => {
                console.error('Error loading fields:', error);
                this.error = error.body ? error.body.message : error.message;
                this.fields = [];
                this.recordExist = false;
                this.loading = false;
            });
    }
    
    shouldHaveLookupFilter(fieldApiName) {
        // Define which fields should have lookup filters
        const fieldsWithFilters = ['Signer__c', 'SBQQ__PrimaryContact__c', 'Main_Contact__c'];
        return fieldsWithFilters.includes(fieldApiName);
    }
    
    getIconNameForObject(objectName) {
        const objectIcons = {
            'Account': 'standard:account',
            'Contact': 'standard:contact',
            'Opportunity': 'standard:opportunity',
            'Lead': 'standard:lead',
            'User': 'standard:user',
            'Product2': 'standard:product',
            'PricebookEntry': 'standard:pricebook',
            'default': 'standard:default'
        };
        return objectIcons[objectName] || objectIcons['default'];
    }
    
    handleInputChange(event) {
        const { name, checked, type } = event.target;
        const value = type === 'checkbox' ? checked : event.target.value;
        
        this.fields = this.fields.map((field) => {
            if (field.apiName === name) {
                return {
                    ...field,
                    value: value,
                    isRequired: field.required && (type === 'checkbox' ? !checked : !value)
                };
            }
            return field;
        });
    }
    
     
    handleLookupSelection(event) {
        const fieldName = event.target.dataset.id;
        console.log('Lookup selection for field:', fieldName);
        console.log('Selected Record:', JSON.stringify(event.detail.selectedRecord));
        
        if (event.detail.selectedRecord != undefined) {
            if (event.detail.selectedRecord === true) {
                // User wants to create new record
                this.loading = true;
                this.fields.forEach(field => {
                    if (field.apiName === fieldName) {
                        if (field.referenceObjectName === 'Contact') {
                            this.createNewContact = true;
                            this.loading = false;
                            this.newRecApiName = field.referenceObjectName;
                            this.newRecordFieldApiName = field.apiName;
                        } else {
                            this.getLookupObjectFields(field.referenceObjectName);
                            this.newRecApiName = field.referenceObjectName;
                            this.newRecordFieldApiName = field.apiName;
                        }
                    }
                });
                return;
            }
            
            const selectedRecord = event.detail.selectedRecord;
            const value = selectedRecord.Id;
            
            // Check if this is a Contact lookup that needs additional validation
            const field = this.fields.find(f => f.apiName === fieldName);
            if (field && field.referenceObjectName === 'Contact') {
                this.validateContactInfo(value, fieldName);
                return;
            }
            
            // For other objects, directly update the field
            this.updateFieldValue(fieldName, value);
            
        } else {
            // Deselect - clear the field value
            this.updateFieldValue(fieldName, null);
        }
    }
    
    validateContactInfo(contactId, fieldName) {
        getContactInfo({ contactId: contactId })
            .then(({ contact, fieldNames }) => {
                console.log('Fetched contact:', contact);
                console.log('Field names:', fieldNames);
                
                // Find missing fields
                const missingFields = fieldNames.filter(field => {
                    if (field === 'Id') return false;
                    return !(field in contact);
                });
                
                console.log('Missing fields:', missingFields);
                
                if (missingFields.length > 0) {
                    this.missingContactInfo = {
                        Id: contact.Id,
                        Name: contact.Name,
                        missingFields: missingFields,
                        fieldApiName: fieldName,
                        iconName: this.getIconNameForObject('Contact')
                    };
                    this.showMissingContactModal = true;
                } else {
                    this.updateFieldValue(fieldName, contactId);
                }
            })
            .catch(error => {
                console.error('Failed to fetch contact info:', error);
                this.showToast('Error', 'Failed to validate contact information', 'error');
            });
    }
    
    updateFieldValue(fieldName, value) {
        this.fields = this.fields.map((field) => {
            if (field.apiName === fieldName) {
                return {
                    ...field,
                    value: value,
                    isRequired: field.required && !value,
                    completefield: false
                };
            }
            return field;
        });
    }
    
    handleContactSave(event) {
        const updatedContactInfo = event.detail;
        
        this.fields = this.fields.map(field => {
            if (field.apiName === updatedContactInfo.fieldApiName) {
                this.newCreatedlookupRecord = {
                    Id: updatedContactInfo.Id,
                    Name: updatedContactInfo.Name,
                    iconName: field.iconName,
                    sobjectType: 'Contact',
                    fieldApiName: field.apiName
                };
                return {
                    ...field,
                    value: updatedContactInfo.Id,
                    isRequired: false,
                    completefield: false
                };
            }
            return field;
        });
        
        this.showMissingContactModal = false;
        this.resetMissingContactInfo();
    }
    
    handleCloseMissingContactModal() {
        this.showMissingContactModal = false;
        
        const fieldApiName = this.missingContactInfo.fieldApiName;
        const lookup = this.template.querySelector(`c-custom-lookup-lwc[data-id="${fieldApiName}"]`);
        if (lookup) {
            lookup.clearSelection();
        }
        
        this.resetMissingContactInfo();
    }
    
    resetMissingContactInfo() {
        this.missingContactInfo = {
            Id: '',
            Name: '',
            Email: '',
            Phone: '',
            fieldApiName: '',
            iconName: ''
        };
    }
    
    handleCloseChildModal() {
        this.createNewContact = false;
    }
    
    handleContactsaveclick(event) {
        if (event.detail.selectedRecord != undefined) {
            const selectedRecord = event.detail.selectedRecord;
            const recordName = selectedRecord.FirstName + ' ' + selectedRecord.LastName;
            const value = selectedRecord.Id;
            
            this.fields = this.fields.map((field) => {
                if (field.apiName === this.newRecordFieldApiName) {
                    this.newCreatedlookupRecord = {
                        Id: value,
                        Name: recordName,
                        iconName: field.iconName,
                        sobjectType: field.referenceObjectName,
                        fieldApiName: field.apiName
                    };
                    return {
                        ...field,
                        value: value,
                        isRequired: false,
                        completefield: false
                    };
                }
                return field;
            });
            this.createNewContact = false;
        }
    }
    
    handleCreateRecordCancelClick() {
        this.newRecordFields = [];
        this.createRecord = false;
        this.newRecApiName = '';
        this.newRecordFieldApiName = '';
    }
    
    handleSubmitNewRecord() {
        this.loading = true;
    }
    
    handleSuccess(event) {
        getNewCreatedRecord({ objectName: this.newRecApiName, recordId: event.detail.id })
            .then((record) => {
                console.log('New record created:', record);
                
                if (record) {
                    const value = event.detail.id;
                    this.fields = this.fields.map((field) => {
                        if (field.apiName === this.newRecordFieldApiName) {
                            this.newCreatedlookupRecord = {
                                Id: value,
                                Name: record.Name,
                                iconName: field.iconName,
                                sobjectType: field.referenceObjectName,
                                fieldApiName: field.apiName
                            };
                            return {
                                ...field,
                                value: value,
                                isRequired: false,
                                completefield: false
                            };
                        }
                        return field;
                    });
                }
            })
            .catch((error) => {
                console.error('Error fetching new record details:', error);
            });
        
        this.newRecordFields = [];
        this.createRecord = false;
        this.loading = false;
    }
    
    getLookupObjectFields(objectApiName) {
        getFieldsApiName({ objectName: objectApiName })
            .then(results => {
                if (results) {
                    this.newRecordFields = results;
                    this.createRecord = true;
                }
                this.loading = false;
            })
            .catch(error => {
                console.error('Error getting object fields:', error);
                this.loading = false;
            });
    }
    
    handleSave() {
        if (this.isReadOnlyMode) {
            return;
        }
        
        this.loading = true;
        
        // Validate required fields
        if (!this.validateFields()) {
            this.loading = false;
            return;
        }
        
        // Prepare field values for update
        const fieldsToUpdate = {};
        this.fields.forEach(field => {
            if (field.value !== undefined) {
                fieldsToUpdate[field.apiName] = field.value === '' ? null : field.value;
            }
        });
        
        // Add Id field for update
        fieldsToUpdate.Id = this.recordId;
        
        // Update record
        updateRecord({ fields: fieldsToUpdate })
            .then(() => {
                this.showToast('Success', 'Record updated successfully', 'success');
                this.editMode = false;
                this.loading = false;
                // Refresh the fields to show updated values
                this.loadFields();
            })
            .catch(error => {
                console.error('Error updating record:', error);
                this.showToast('Error', 'Error updating record: ' + (error.body ? error.body.message : error.message), 'error');
                this.loading = false;
            });
    }
    
    handleCancel() {
        // Reload fields to reset any changes
        this.editMode = false;
        this.loadFields();
    }
    
    validateFields() {
        let isValid = true;
        const requiredFields = this.fields.filter(field => field.isRequired);
        
        requiredFields.forEach(field => {
            let inputElement;
            let isFieldValid = true;
            
            if (field.isTextField || field.isNumberField || field.isTextareaField || field.isDateField || field.isDateTimeField) {
                inputElement = this.template.querySelector(`lightning-input[data-id="${field.apiName}"]`);
                if (!inputElement) {
                    inputElement = this.template.querySelector(`lightning-textarea[data-id="${field.apiName}"]`);
                }
                isFieldValid = inputElement && inputElement.value;
            } else if (field.isPicklistField) {
                inputElement = this.template.querySelector(`lightning-combobox[data-id="${field.apiName}"]`);
                isFieldValid = inputElement && inputElement.value;
            } else if (field.isLookupField) {
                isFieldValid = field.value;
            } else if (field.isCheckboxField) {
                isFieldValid = true; // Checkbox fields are typically always valid
            }
            
            if (!isFieldValid) {
                isValid = false;
                if (inputElement && inputElement.reportValidity) {
                    inputElement.reportValidity();
                } else if (field.isLookupField) {
                    // Set error flag for lookup fields
                    field.completefield = true;
                }
            }
        });
        
        if (!isValid) {
            this.showToast('Error', 'Please fill out all required fields.', 'error');
        }
        
        return isValid;
    }
    
    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title,
                message: message,
                variant: variant
            })
        );
    }
}