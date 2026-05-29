import { LightningElement, api, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getOpportunityFieldSetData from '@salesforce/apex/OpportunityUtil.getOpportunityFieldSetData';
import cloneOpportunityRecord from '@salesforce/apex/OpportunityUtil.cloneOpportunityRecord';

export default class CloneOpportunityModal extends NavigationMixin(LightningElement) {
    @api recordId;
    
    loading = true;
    isCloning = false;
    isRenewal = false;
    error = '';
    accountName = '';
    accountId = '';
    fields = [];
    predefinedFieldNames = [];
    fieldValues = {};
    recordExist = false;
    wireRecordId;
    newCreatedlookupRecord = {};

    connectedCallback() {
        this.recordId = this.wireRecordId;
        this.loadOpportunityData();
    }

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            this.wireRecordId = currentPageReference.state.recordId;
        }
    }

    loadOpportunityData() {
        this.loading = true;
        getOpportunityFieldSetData({ opportunityId: this.recordId })
            .then(result => {
                const opportunity = result.opportunity;
                const popupFields = result.popupFields;
                const predefinedFieldNames = result.predefinedFieldNames;
                
                this.accountName = opportunity.Account?.Name || '';
                this.accountId = opportunity.AccountId;
                this.fields = this.processFieldDetails(popupFields);
                this.predefinedFieldNames = predefinedFieldNames || [];
                this.recordExist = true;
                this.loading = false;
            })
            .catch(error => {
                this.error = 'Error loading opportunity data: ' + 
                           (error.body?.message || error.message);
                this.loading = false;
                this.recordExist = false;
            });
    }

    processFieldDetails(fieldDetails) {
        return fieldDetails.map(field => {
            let fieldValue = field.value;
            
            // Format date values
            if (field.type === 'DATE' || field.type === 'DATETIME') {
                if (fieldValue) {
                    fieldValue = this.formatDate(fieldValue);
                }
            }
            
            // Store initial values (except account field which is locked)
            if (!field.isAccountField) {
                this.fieldValues[field.apiName] = fieldValue;
            }
            
            // Determine field types
            const isAccountField = field.isAccountField;
            const isLookupField = field.type === 'REFERENCE' && !isAccountField;
            const isDateField = field.type === 'DATE' || field.type === 'DATETIME';
            const isPicklistField = field.type === 'PICKLIST';
            const isTextAreaField = field.type === 'TEXTAREA';
            const isCheckboxField = field.type === 'BOOLEAN';
            const isCurrencyField = field.type === 'CURRENCY';
            const isNumberField = (field.type === 'DOUBLE' || field.type === 'INTEGER' || field.type === 'PERCENT') && !isCurrencyField;
            const isTextField = !isAccountField && !isLookupField && !isDateField && !isPicklistField && 
                               !isTextAreaField && !isCheckboxField && !isCurrencyField && !isNumberField;
            
            return {
                apiName: field.apiName,
                label: field.label,
                isRequired: field.required,
                type: field.type,
                value: fieldValue,
                accountName: field.accountName,
                isAccountField: isAccountField,
                isLookupField: isLookupField,
                isDateField: isDateField,
                isPicklistField: isPicklistField,
                isTextAreaField: isTextAreaField,
                isCheckboxField: isCheckboxField,
                isCurrencyField: isCurrencyField,
                isNumberField: isNumberField,
                isTextField: isTextField,
                referenceObjectName: field.referenceObjectName,
                refObjectLabel: field.refObjectLabel,
                iconName: this.getIconName(field.referenceObjectName),
                picklistOptions: [],
                isDisabled: false,
                hasLookupFilter: false,
                completefield: false
            };
        });
    }

    getIconName(referenceObjectName) {
        const iconMap = {
            'User': 'standard:user',
            'Contact': 'standard:contact',
            'Account': 'standard:account',
            'Pricebook2': 'standard:pricebook'
        };
        return iconMap[referenceObjectName] || 'standard:default';
    }

    formatDate(dateValue) {
        if (!dateValue) return null;
        const date = new Date(dateValue);
        const year = date.getFullYear();
        const month = String(date.getMonth() + 1).padStart(2, '0');
        const day = String(date.getDate()).padStart(2, '0');
        return `${year}-${month}-${day}`;
    }

    handleRenewalChange(event) {
        this.isRenewal = event.target.checked;
    }

    handleInputChange(event) {
        const fieldName = event.target.name || event.target.dataset.id;
        let fieldValue;

        if (event.target.type === 'checkbox') {
            fieldValue = event.target.checked;
        } else {
            fieldValue = event.target.value;
        }

        this.fieldValues[fieldName] = fieldValue;

        // Clear error when user makes changes
        if (this.error) {
            this.error = '';
        }

        // Clear validation error for specific field
        this.fields = this.fields.map(field => {
            if (field.apiName === fieldName) {
                return { ...field, completefield: false };
            }
            return field;
        });
    }

  handleLookupSelection(event) {
    const fieldName = event.target.fieldapi;
    const selectedRecord = event.detail.selectedRecord;
    
    // UPDATED: Extract the ID correctly - selectedRecord might be an object or string
    let selectedId;
    if (typeof selectedRecord === 'object' && selectedRecord !== null) {
        // If it's an object, try to get the Id property
        selectedId = selectedRecord.Id || selectedRecord.id || selectedRecord.value;
    } else {
        // If it's already a string, use it directly
        selectedId = selectedRecord;
    }
    
    this.fieldValues[fieldName] = selectedId;

    // Clear error
    if (this.error) {
        this.error = '';
    }

    // Clear validation error for specific field
    this.fields = this.fields.map(field => {
        if (field.apiName === fieldName) {
            return { ...field, completefield: false, value: selectedId };
        }
        return field;
    });
    
    // Log to verify the value is captured correctly
    console.log('Lookup selected - Field:', fieldName, 'ID:', selectedId, 'Original:', selectedRecord);
}

    handleClose() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    validateFields() {
        let isValid = true;
        let updatedFields = [];

        for (let field of this.fields) {
            let fieldCopy = { ...field };
            
            if (field.isRequired && !field.isAccountField) {
                const value = this.fieldValues[field.apiName];
                
                if (value === null || value === undefined || value === '') {
                    fieldCopy.completefield = true;
                    isValid = false;
                    
                    if (!this.error) {
                        this.error = `${field.label} is required`;
                    }
                }
            }
            
            updatedFields.push(fieldCopy);
        }

        this.fields = updatedFields;
        return isValid;
    }

   handleSave() {
    // Validate fields
    if (!this.validateFields()) {
        this.showToast('Error', 'Please complete all required fields', 'error');
        return;
    }

    this.isCloning = true;
    this.loading = true;
    this.error = '';

    // Sanitize the field values to ensure only IDs are sent for lookup fields
    const sanitizedFieldValues = {};
    Object.keys(this.fieldValues).forEach(key => {
        let value = this.fieldValues[key];
        
        // If value is an object, try to extract the ID
        if (typeof value === 'object' && value !== null) {
            sanitizedFieldValues[key] = value.Id || value.id || value.value || null;
        } else {
            sanitizedFieldValues[key] = value;
        }
    });

    // Add renewal flag to field values
    const cloneData = {
        ...sanitizedFieldValues,
        isRenewal: this.isRenewal
    };

    // Log the data being sent
    console.log('Clone data being sent:', JSON.stringify(cloneData));

    cloneOpportunityRecord({
        originalOpportunityId: this.recordId,
        fieldValues: cloneData
    })
        .then(newOpportunityId => {
            this.showToast('Success', 'Opportunity cloned successfully', 'success');
            
            // Close the modal
            this.dispatchEvent(new CloseActionScreenEvent());
            
            // Navigate to the new opportunity
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: newOpportunityId,
                    objectApiName: 'Opportunity',
                    actionName: 'view'
                }
            });
        })
        .catch(error => {
            const errorMsg = error.body?.message || error.message || 'Unknown error occurred';
            this.error = errorMsg;
            this.showToast('Error', 'Error cloning opportunity: ' + errorMsg, 'error');
            this.isCloning = false;
            this.loading = false;
        });
}

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
            mode: variant === 'error' ? 'dismissable' : 'pester'
        });
        this.dispatchEvent(event);
    }


}