import { LightningElement, api, wire, track } from 'lwc';
import { getRecord } from 'lightning/uiRecordApi';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

// Apex methods to import
//import getFieldSetMembers from '@salesforce/apex/CPQQuoteCloneController.getFieldSetMembers';
//import cloneQuote from '@salesforce/apex/CPQQuoteCloneController.cloneQuote';

export default class CpqQuoteCloneForm extends NavigationMixin(LightningElement) {
    @api recordId;       // Original quote ID
    @api objectApiName;  // Should be 'SBQQ__Quote__c'
    @api fieldSetName;   // Name of the field set to use

    @track quoteData;    // Original quote data
    @track fieldSetMembers = []; // Fields from field set
    @track isLoading = true;
    @track error;

    recordTypeId;
    clonedQuoteId;

    // Get object info to determine record type
    @wire(getObjectInfo, { objectApiName: 'SBQQ__Quote__c' })
    objectInfo({ error, data }) {
        if (data) {
            this.recordTypeId = data.defaultRecordTypeId;
            console.log('Retrieved recordTypeId:', this.recordTypeId);
        } else if (error) {
            console.error('Error loading object info:', error);
            this.error = 'Error loading object info: ' + error.body.message;
        }
    }

    // Load the original quote data
    @wire(getRecord, { recordId: '$recordId', layoutTypes: ['Full'] })
    wiredQuote({ error, data }) {
        if (data) {
            console.log('Retrieved quote data:', data);
            this.quoteData = data;
            this.loadFieldSetMembers();
        } else if (error) {
            console.error('Error loading quote:', error);
            this.error = 'Error loading quote: ' + error.body.message;
            this.isLoading = false;
        }
    }

    // Load field set members
    loadFieldSetMembers() {
        if (this.fieldSetName) {
            console.log('Loading field set members for', this.fieldSetName);
            getFieldSetMembers({ objectName: this.objectApiName, fieldSetName: this.fieldSetName })
                .then(result => {
                    console.log('Retrieved field set members:', result);
                    // Process field set members and set values from original quote
                    this.processFieldSetMembers(result);
                    this.isLoading = false;
                })
                .catch(error => {
                    console.error('Error loading field set:', error);
                    this.error = 'Error loading field set: ' + error.body.message;
                    this.isLoading = false;
                });
        } else {
            this.error = 'Field set name is required';
            this.isLoading = false;
        }
    }

    // Process field set members and set values from original quote
    processFieldSetMembers(fieldSetMembersData) {
        this.fieldSetMembers = fieldSetMembersData.map(field => {
            const fieldPath = field.apiName;
            let fieldValue = null;

            // Get the value from the original quote if available
            if (this.quoteData && this.quoteData.fields) {
                if (fieldPath.includes('.')) {
                    // Handle relationship fields
                    const parts = fieldPath.split('.');
                    let currentObj = this.quoteData.fields;
                    for (let i = 0; i < parts.length; i++) {
                        if (currentObj[parts[i]] && i < parts.length - 1) {
                            currentObj = currentObj[parts[i]].value;
                        } else if (currentObj[parts[i]]) {
                            fieldValue = currentObj[parts[i]].value;
                        }
                    }
                } else {
                    // Handle direct fields
                    if (this.quoteData.fields[fieldPath]) {
                        fieldValue = this.quoteData.fields[fieldPath].value;
                    }
                }
            }

            // Set ApprovalStatus__c to empty string
            if (fieldPath === 'ApprovalStatus__c') {
                fieldValue = '';
            }

            console.log(`Field ${fieldPath} initialized with value:`, fieldValue);

            return {
                ...field,
                value: fieldValue
            };
        });
    }

    // Handle form submit
    handleSubmit(event) {
        event.preventDefault();
        console.log('Form submit initiated');
        this.isLoading = true;

        // Get form data
        const fields = event.detail.fields;
        console.log('Submitting form with fields:', JSON.parse(JSON.stringify(fields)));

        // Clone the quote using the form data
        cloneQuote({
            originalQuoteId: this.recordId,
            quoteFields: fields
        })
            .then(result => {
                console.log('Clone successful, new quote ID:', result);
                this.clonedQuoteId = result;
                this.isLoading = false;
                setTimeout(() => {
                    this.handleSuccess();
                }, 2000);
            })
            .catch(error => {
                console.error('Error cloning quote:', error);
                let errorMessage = 'Error cloning quote: ';
                if (error.body && error.body.message) {
                    errorMessage += error.body.message;
                } else {
                    errorMessage += JSON.stringify(error);
                }
                this.error = errorMessage;
                this.isLoading = false;
            });
    }

    // Handle successful save
    // Handle successful save
    handleSuccess() {
        console.log('Success handler called');
        const url = `/lightning/r/SBQQ__Quote__c/${this.clonedQuoteId}/view`;
        window.location.href = url;
    }

    // Handle cancel button
    handleCancel() {
        // Navigate back to the original quote
        const url = `/lightning/r/SBQQ__Quote__c/${this.recordId}/view`;
        window.location.href = url;
    }

    showSuccessToast() {
        const evt = new ShowToastEvent({
            title: 'Success',
            message: 'Quote cloned successfully',
            variant: 'success',
            mode: 'dismissable'
        });
        this.dispatchEvent(evt);
    }
}