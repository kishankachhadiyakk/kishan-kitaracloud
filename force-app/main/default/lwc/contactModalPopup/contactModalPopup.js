import { LightningElement, api, track } from 'lwc';
import updateContactFields from '@salesforce/apex/ContactUpdateController.updateContactFields';
import getFieldTypeInfo from '@salesforce/apex/ContactUpdateController.getFieldTypeInfo';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import EMAIL_REGEX from '@salesforce/label/c.EmailValidationRegex';


export default class ContactModalPopup extends LightningElement {
    emailRegex = new RegExp(EMAIL_REGEX, 'i');

    @api contactInfo = {
        Id: '',
        Name: '',
        fieldApiName: '',
        missingFields: [], 
        iconName: ''
    };

    @track fields = [];
    loading = false;

    connectedCallback() {
        console.log('ContactModalPopup connectedCallback - contactInfo:', this.contactInfo);
        this.initializeFields();
    }

    initializeFields() {
        // Get field type information from Apex
        getFieldTypeInfo({ fieldApiNames: this.contactInfo.missingFields })
            .then(fieldInfos => {
                this.fields = fieldInfos.map(fieldInfo => {
                    return {
                        apiName: fieldInfo.apiName,
                        label: fieldInfo.label || fieldInfo.apiName,
                        value: '',
                        isRequired: true,
                        isTextField: true,
                        isNumberField: false,
                        isCheckboxField: false,
                        isTextareaField: false,
                        isPicklistField: false,
                        isEmailField: false,
                        picklistOptions: [],
                        fieldType: fieldInfo.fieldType
                    };
                });

                // Set specific types per field based on fieldType
                this.fields = this.fields.map(field => {
                    if (field.apiName.toLowerCase().includes('email')) {
                        return { ...field, isTextField: false, isEmailField: true };
                    }
                    if (field.fieldType && field.fieldType.toLowerCase() === 'phone') {
                        return { ...field, isTextField: false, isNumberField: true };
                    }
                    if (field.apiName.toLowerCase().includes('description') || field.apiName.toLowerCase().includes('notes')) {
                        return { ...field, isTextField: false, isTextareaField: true };
                    }
                    if (field.fieldType && field.fieldType.toLowerCase() === 'boolean') {
                        return { ...field, isTextField: false, isCheckboxField: true };
                    }
                    if (field.fieldType && field.fieldType.toLowerCase() === 'picklist') {
                        return { ...field, isTextField: false, isPicklistField: true };
                    }
                    return field;
                });
            })
            .catch(error => {
                console.error('Error getting field type info:', error);
                // Fallback to original logic if Apex call fails
                //this.initializeFieldsFallback();
            });
    }

    handleInputChange(event) {
        const fieldName = event.target.name;
        const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;

        this.fields = this.fields.map(field => {
            if (field.apiName === fieldName) {
                return { ...field, value };
            }
            return field;
        });
    }

   handleInputBlur(event) {
        const fieldName = event.target.name;
        const value = event.target.value;
        const field = this.fields.find(f => f.apiName === fieldName);
        
        if (!field) return;

        const inputCmp = event.target;
        
        // Clear previous custom validity
        inputCmp.setCustomValidity('');

        // Check if required field is empty
        if (field.isRequired && !value) {
            inputCmp.setCustomValidity(`${field.label} is required.`);
            inputCmp.reportValidity();
            return;
        }

        // Phone validation for number fields (phone type)
        if (field.isNumberField && field.fieldType && field.fieldType.toLowerCase() === 'phone' && value) {
            const phoneRegex = /^[\+\-\(\)\s\d]+$/;
            if (!phoneRegex.test(value)) {
                inputCmp.setCustomValidity('Only numbers are accepted in this field.');
                inputCmp.reportValidity();
                return;
            }

            // Additional validation: ensure there are at least some digits
            const hasDigits = /\d/.test(value);
            if (!hasDigits) {
                inputCmp.setCustomValidity('Phone number must contain at least one digit.');
                inputCmp.reportValidity();
                return;
            }
        }

         inputCmp.reportValidity();
    }

    handleEmailBlur(event) {
        const fieldName = event.target.name;
        const value = event.target.value;

        const inputCmp = event.target;
        
        inputCmp.setCustomValidity('');

        if (value && !this.emailRegex.test(value)) {
            inputCmp.setCustomValidity('Please enter a valid email address.');
        }

        inputCmp.reportValidity();
    }

    handleSaveClick() {
        console.log('Save button clicked');
        console.log('Current contactInfo:', this.contactInfo);
        this.loading = true;

        const updates = {};
        let isValid = true;

        const phoneRegex = /^[\+\-\(\)\s\d]+$/;
        
        if (!this.fields || !Array.isArray(this.fields)) {
            console.error('Fields is not available or not an array');
            this.loading = false;
            return;
        }

        this.fields.forEach(field => {
            if (!field || !field.apiName) {
                console.warn('Invalid field found:', field);
                return;
            }

            const inputCmp = this.template.querySelector(`[data-id="${field.apiName}"]`);
            if (!inputCmp) {
                console.warn(`Input not found for field: ${field.apiName}`);
                return;
            }

            const value = field.isCheckboxField ? inputCmp.checked : inputCmp.value;
            updates[field.apiName] = value;

            inputCmp.setCustomValidity('');

            if (field.isRequired && !value) {
                inputCmp.setCustomValidity(`${field.label} is required.`);
                isValid = false;
            }

                    // ✅ Email validation
            if (field.isEmailField && value) {
                if (!this.emailRegex.test(value)) {
                    inputCmp.setCustomValidity('Please enter a valid email address.');
                    isValid = false;
                }
            }

            if (field.isNumberField && field.fieldType && field.fieldType.toLowerCase() === 'phone' && value) {
                if (!phoneRegex.test(value)) {
                    inputCmp.setCustomValidity('Only numbers are accepted in this field.');
                    isValid = false;
                } else if (!/\d/.test(value)) {
                    inputCmp.setCustomValidity('Phone number must contain at least one digit.');
                    isValid = false;
                }
            }
  
            inputCmp.reportValidity();
        });

        if (!isValid) {
            this.loading = false;
            return; 
        }

        if (!this.contactInfo || !this.contactInfo.Id) {
            console.error('No Contact Id provided');
            this.loading = false;
            return;
        }

        updateContactFields({ contactId: this.contactInfo.Id, fieldValues: updates })
            .then(() => {
                let updatedName = this.contactInfo.Name;

                const nameField = this.fields.find(f => f.apiName.toLowerCase() === 'name');
                if (nameField && nameField.value) {
                    updatedName = nameField.value;
                }

                const eventDetail = {
                    ...updates,
                    Id: this.contactInfo.Id || '',
                    Name: updatedName || '',
                    fieldApiName: this.contactInfo.fieldApiName || ''
                };

                console.log('Dispatching save event with detail:', eventDetail);

                this.dispatchEvent(new CustomEvent('save', {
                    detail: eventDetail,
                    bubbles: true,
                    composed: true
                }));

                this.handleClose();
            })
            .catch(error => {
                console.error('Error updating contact:', error);
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error updating contact',
                    message: (error.body && error.body.message) || error.message || 'Unknown error',
                    variant: 'error'
                }));
            })
            .finally(() => {
                this.loading = false;
            });
    }

    handleClose() {
        console.log('Closing modal...');
        this.dispatchEvent(new CustomEvent('close', {
            bubbles: true,
            composed: true
        }));
    }

    handleCancelClick() {
        this.dispatchEvent(new CustomEvent('close'));
    }
}