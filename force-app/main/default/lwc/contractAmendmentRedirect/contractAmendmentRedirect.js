import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference, NavigationMixin } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
 
// Apex Methods from ContractAmendmentCtrl
import getFieldSetFields      from '@salesforce/apex/ContractAmendmentCtrl.getFieldSetFields';
import updateContractFields   from '@salesforce/apex/ContractAmendmentCtrl.updateContractFields';
import getPicklistValues      from '@salesforce/apex/ContractAmendmentCtrl.getPicklistValues';
import getFieldsApiName       from '@salesforce/apex/ContractAmendmentCtrl.retrieveFieldsApiName';
import getNewCreatedRecord    from '@salesforce/apex/ContractAmendmentCtrl.retrieveNewCreatedRecord';
 
// Custom Label: store the fieldset name e.g. "Amendment"
import ContractFieldSetLabel  from '@salesforce/label/c.Contract_Amendment_Field_Set_Name';
 
// ─── Fieldset name to use – matches the Fieldset you created on Contract ───────
// If you do NOT want to use a Custom Label, just hardcode: 'Amendment'
const FIELD_SET_NAME = ContractFieldSetLabel || 'Amendment';

export default class ContractAmendmentRedirect extends NavigationMixin(LightningElement) {
    // ── Public ─────────────────────────────────────────────────────────────────
    @api recordId;          // Contract record Id (injected by Quick Action)
 
    // ── Tracked ────────────────────────────────────────────────────────────────
    @track fields        = [];
    @track error;
    @track recordExist   = false;
 
    // Spinner
    loading = false;
 
    // New-record modal (lookup quick-create)
    createRecord            = false;
    @track newRecApiName    = '';
    @track newRecLabel      = '';
    @track newRecordFieldApiName = '';
    @track newCreatedlookupRecord;
    @track newRecordFields  = [];
 
    // Internal: record id resolved from page ref (Quick Action passes via state)
    wireRecordId;
 
    // ── Wire: resolve recordId from page reference ──────────────────────────────
    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            this.wireRecordId = currentPageReference.state.recordId;
        }
    }
 
    // ── Lifecycle ───────────────────────────────────────────────────────────────
    connectedCallback() {
        // recordId is set by the @api property when used as a Quick Action on
        // the record page; wireRecordId is the fallback from page state.
        if (!this.recordId) {
            this.recordId = this.wireRecordId;
        }
 
        // Widen the quick-action modal to 90 %
        const style = document.createElement('style');
        style.innerHTML = `
            .slds-modal__container {
                max-width: 50% !important;
                width:     50% !important;
            }
        `;
        document.head.appendChild(style);
 
        if (this.recordId) {
            this.loading = true;
            this.fetchFields();
        } else {
            this.error = 'Unable to determine the Contract record Id. Please reopen this action.';
        }
    }
 
    // ── Fetch field-set fields ──────────────────────────────────────────────────
    fetchFields() {
        getFieldSetFields({ fieldSetName: FIELD_SET_NAME, recordId: this.recordId })
            .then(result => {
                const fieldsWithFlags = result.map(field => ({
                    ...field,
                    // ── Field-type flags ────────────────────────────────────────
                    isAccountField   : field.apiName === 'AccountId',
                    isTextField      : (field.type === 'STRING' || field.type === 'TEXTAREA'),
                    isPicklistField  : field.type === 'PICKLIST',
                    isCheckboxField  : field.type === 'BOOLEAN',
                    isNumberField    : field.type === 'DOUBLE' || field.type === 'INTEGER',
                    isDateField      : field.type === 'DATE',
                    isCurrencyField  : field.type === 'CURRENCY',
                    // Lookup: REFERENCE fields that are NOT the Account owner field
                    isLookupField    : field.type === 'REFERENCE' && field.apiName !== 'AccountId',
                    // ── Misc ────────────────────────────────────────────────────
                    isRequired       : field.required,
                    isDisabled       : false,
                    hasLookupFilter  : false,           // set true per-field if needed
                    iconName         : this.getIconNameForObject(field.referenceObjectName),
                    picklistOptions  : [],
                    completefield    : false
                }));
 
                // Resolve picklist options in parallel
                const picklistPromises = fieldsWithFlags
                    .filter(f => f.isPicklistField)
                    .map(field =>
                        getPicklistValues({ objectName: 'Contract', fieldName: field.apiName })
                            .then(options => { field.picklistOptions = options; })
                            .catch(err => console.error('Picklist fetch error:', err))
                    );
 
                Promise.all(picklistPromises).then(() => {
                    this.fields      = fieldsWithFlags;
                    this.recordExist = fieldsWithFlags.length > 0;
                    this.error       = null;
                    this.loading     = false;
                });
            })
            .catch(error => {
                this.error   = error?.body?.message || 'Error loading fields.';
                this.loading = false;
                this.fields  = [];
            });
    }
 
    // ── Input change handler ────────────────────────────────────────────────────
    handleInputChange(event) {
        const { name, type } = event.target;
        const value = type === 'checkbox' ? event.target.checked : event.target.value;
 
        this.fields = this.fields.map(field => {
            if (field.apiName === name) {
                return {
                    ...field,
                    value,
                    isRequired: field.isRequired   // keep original required flag
                };
            }
            return field;
        });
    }
 
    // ── Lookup selection handler ────────────────────────────────────────────────
    handleLookupSelection(event) {
        const fieldName = event.target.dataset.id;
 
        if (event.detail.selectedRecord !== undefined) {
            // User clicked "New Record" inside the lookup
            if (event.detail.selectedRecord === true) {
                this.loading = true;
                this.fields.forEach(field => {
                    if (field.apiName === fieldName) {
                        this.getLookupObjectFields(field.referenceObjectName);
                        this.newRecApiName          = field.referenceObjectName;
                        this.newRecLabel            = field.refObjectLabel;
                        this.newRecordFieldApiName  = field.apiName;
                    }
                });
                return;
            }
 
            // Record selected
            const value = event.detail.selectedRecord.Id;
            this.fields = this.fields.map(field =>
                field.apiName === fieldName
                    ? { ...field, value, completefield: false }
                    : field
            );
        } else {
            // Record cleared
            this.fields = this.fields.map(field =>
                field.apiName === fieldName
                    ? { ...field, value: undefined }
                    : field
            );
        }
    }
 
    // ── Cancel ──────────────────────────────────────────────────────────────────
    handleClose() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }
 
    // ── Save & navigate to SBQQ AmendContract VF page ──────────────────────────
    handleSave() {
        this.loading = true;
 
        if (!this.validateFields()) {
            this.loading = false;
            return;
        }
 
        // Build key-value map of field api name → value
        const fieldValues = this.fields.reduce((acc, field) => {
            acc[field.apiName] = field.value;
            return acc;
        }, {});
 
        updateContractFields({ fieldValues, recordId: this.recordId })
            .then(() => {
                this.loading = false;
                this.error   = null;
 
                // Navigate to the CPQ Amend Contract Visualforce page
                this[NavigationMixin.Navigate]({
                    type: 'standard__webPage',
                    attributes: {
                        url: `/apex/SBQQ__AmendContract?id=${this.recordId}`
                    }
                });
            })
            .catch(error => {
                this.loading = false;
                const message = error?.body?.message || 'An unexpected error occurred.';
                this.dispatchEvent(
                    new ShowToastEvent({
                        title  : 'Error saving Contract',
                        message: message,
                        variant: 'error',
                        mode   : 'sticky'
                    })
                );
            });
    }
 
    // ── Validation ──────────────────────────────────────────────────────────────
    validateFields() {
        let isValid = true;
 
        this.fields.filter(f => f.isRequired).forEach(field => {
            let inputElement;
            let isFieldValid = true;
 
            if (field.isTextField || field.isNumberField || field.isDateField || field.isCurrencyField) {
                inputElement  = this.template.querySelector(`lightning-input[data-id="${field.apiName}"]`);
                isFieldValid  = inputElement && inputElement.value;
            } else if (field.isPicklistField) {
                inputElement  = this.template.querySelector(`lightning-combobox[data-id="${field.apiName}"]`);
                isFieldValid  = inputElement && inputElement.value;
            } else if (field.isLookupField) {
                inputElement  = this.template.querySelector(`c-custom-lookup-lwc[data-id="${field.apiName}"]`);
                isFieldValid  = !!field.value;
            } else if (field.isCheckboxField) {
                // Checkboxes are always "filled" — skip required check
                isFieldValid = true;
            }
 
            if (!isFieldValid) {
                isValid = false;
                if (inputElement?.reportValidity) {
                    inputElement.reportValidity();
                } else if (field.isLookupField) {
                    // Show inline error for custom lookup
                    this.fields = this.fields.map(f =>
                        f.apiName === field.apiName ? { ...f, completefield: true } : f
                    );
                }
            }
        });
 
        if (!isValid) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title  : 'Validation Error',
                    message: 'Please fill out all required fields.',
                    variant: 'error'
                })
            );
        }
 
        return isValid;
    }
 
    // ── Lookup quick-create helpers ─────────────────────────────────────────────
    getLookupObjectFields(objectApiName) {
        getFieldsApiName({ objectName: objectApiName })
            .then(results => {
                if (results) {
                    this.newRecordFields = results;
                    this.createRecord    = true;
                }
                this.loading = false;
            })
            .catch(error => {
                console.error('Error fetching lookup object fields:', JSON.stringify(error));
                this.loading = false;
            });
    }
 
    handleCreateRecordCancelClick() {
        this.newRecordFields        = [];
        this.createRecord           = false;
        this.newRecApiName          = '';
        this.newRecordFieldApiName  = '';
    }
 
    handleSuccess(event) {
        getNewCreatedRecord({ objectName: this.newRecApiName, recordId: event.detail.id })
            .then(record => {
                if (record) {
                    const value = event.detail.id;
                    this.fields = this.fields.map(field => {
                        if (field.apiName === this.newRecordFieldApiName) {
                            this.newCreatedlookupRecord = JSON.parse(JSON.stringify({
                                Id          : value,
                                Name        : record.Name,
                                iconName    : field.iconName,
                                sobjectType : field.referenceObjectName,
                                fieldApiName: field.apiName
                            }));
                            return { ...field, value };
                        }
                        return field;
                    });
                }
            })
            .catch(error => console.error('Error fetching new record:', error));
 
        this.newRecordFields        = [];
        this.createRecord           = false;
        this.loading                = false;
    }
 
    handleSubmitNewRecord(event) {
        event.preventDefault();
 
        const inputFields = this.template.querySelectorAll('lightning-input-field');
        let isValid = true;
 
        inputFields.forEach(field => {
            if (field.required && !field.value) {
                isValid = false;
                field.reportValidity();
            }
        });
 
        if (isValid) {
            this.template.querySelector('lightning-record-edit-form').submit();
        } else {
            this.dispatchEvent(
                new ShowToastEvent({
                    title  : 'Error',
                    message: 'Please complete all required fields.',
                    variant: 'error'
                })
            );
        }
    }
 
    // ── Utility ─────────────────────────────────────────────────────────────────
    getIconNameForObject(objectName) {
        const objectIcons = {
            'Account'     : 'standard:account',
            'Contact'     : 'standard:contact',
            'Opportunity' : 'standard:opportunity',
            'Contract'    : 'standard:contract',
            'Product2'    : 'standard:product',
            'Pricebook2'  : 'standard:price_books',
            'default'     : 'standard:default'
        };
        return objectIcons[objectName] || objectIcons['default'];
    }
}