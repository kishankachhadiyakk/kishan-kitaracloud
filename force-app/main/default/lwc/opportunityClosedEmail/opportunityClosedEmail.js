import { LightningElement, api, track, wire } from 'lwc';
import { subscribe, unsubscribe, onError } from 'lightning/empApi';
import { updateRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';

// Import Apex method
import getFieldSetData from '@salesforce/apex/OpportunityClosedWonSendEmail.getFieldSetData';

// Import Opportunity Id field
import ID_FIELD from '@salesforce/schema/Opportunity.Id';

export default class OpportunityClosedEmail extends LightningElement {
    @api recordId;
    @api fieldSetName = 'Opportunity_Closed'; // Default field set name - can be made configurable

    @track isModalOpen = false;
    @track isSaving = false;
    @track isLoading = true;
    @track checkboxOptions = [];

    subscription = {};
    channelName = '/event/Opportunity_Closed_Won_Event__e';
    wiredFieldSetResult;
    fieldSetMembers = [];

    // Wire to get field set data and current values
    @wire(getFieldSetData, { recordId: '$recordId', fieldSetName: '$fieldSetName' })
    wiredFieldSet(result) {
        this.wiredFieldSetResult = result;
        if (result.data) {
            console.log('Field set data received:', result.data);
            this.fieldSetMembers = result.data.fieldDetails || [];
            this.initializeCheckboxOptions(result.data);
            this.isLoading = false;
        } else if (result.error) {
            console.error('Error loading field set:', result.error);
            this.showToast('Error', 'Failed to load field set: ' + this.reduceErrors(result.error), 'error');
            this.isLoading = false;
        }
    }

    initializeCheckboxOptions(data) {
        if (!data.fieldDetails) {
            this.checkboxOptions = [];
            return;
        }

        // Build checkbox options from field details
        this.checkboxOptions = data.fieldDetails.map(detail => {
            return {
                label: detail.label,
                value: detail.apiName,
                checked: detail.value || false,
                required: detail.required,
                type: detail.type
            };
        });

        console.log('Initialized checkbox options:', this.checkboxOptions);
    }

    connectedCallback() {
        console.log('Component connected, subscribing to platform event...');
        this.handleSubscribe();
        this.registerErrorListener();
    }

    disconnectedCallback() {
        console.log('Component disconnecting, unsubscribing...');
        this.handleUnsubscribe();
    }

    handleSubscribe() {
        const messageCallback = (response) => {
            console.log('Platform Event received:', JSON.stringify(response));

            const eventOppId = response.data.payload.Opportunity_Id__c;
            console.log('Event Opportunity ID:', eventOppId);
            console.log('Current Record ID:', this.recordId);

            if (eventOppId === this.recordId) {
                console.log('IDs match! Opening modal...');
                this.isModalOpen = true;
            } else {
                console.log('IDs do not match. Not opening modal.');
            }
        };

        subscribe(this.channelName, -1, messageCallback).then(response => {
            console.log('Successfully subscribed to channel:', this.channelName);
            this.subscription = response;
        }).catch(error => {
            console.error('Error subscribing to platform event:', JSON.stringify(error));
        });
    }

    registerErrorListener() {
        onError(error => {
            console.error('EmpApi error: ', JSON.stringify(error));
        });
    }

    handleUnsubscribe() {
        unsubscribe(this.subscription, response => {
            console.log('Unsubscribed from channel');
        });
    }

    handleCheckboxChange(event) {
        const fieldName = event.target.value;
        const isChecked = event.target.checked;

        console.log(`Checkbox ${fieldName} changed to:`, isChecked);

        this.checkboxOptions = this.checkboxOptions.map(option => {
            if (option.value === fieldName) {
                return { ...option, checked: isChecked };
            }
            return option;
        });
    }

    async handleSave() {
        this.isSaving = true;

        try {
            // Build the fields object for update
            const fields = {};
            fields[ID_FIELD.fieldApiName] = this.recordId;

            // Add checkbox field values from field set
            this.checkboxOptions.forEach(option => {
                fields[option.value] = option.checked;
            });

            console.log('Updating opportunity with fields:', fields);

            const recordInput = { fields };
            await updateRecord(recordInput);

            console.log('Opportunity updated successfully');

            // Refresh the wired data
            await refreshApex(this.wiredFieldSetResult);

            this.showToast('Success', 'Opportunity updated successfully', 'success');
            this.closeModal();

        } catch (error) {
            console.error('Error updating opportunity:', error);
            this.showToast('Error', this.reduceErrors(error), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    handleCancel() {
        console.log('User clicked Skip');
        this.closeModal();
    }

    closeModal() {
        this.isModalOpen = false;
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }

    // Helper method to reduce errors
    reduceErrors(errors) {
        if (!Array.isArray(errors)) {
            errors = [errors];
        }

        return (
            errors
                .filter(error => !!error)
                .map(error => {
                    if (Array.isArray(error.body)) {
                        return error.body.map(e => e.message);
                    } else if (error.body && typeof error.body.message === 'string') {
                        return error.body.message;
                    } else if (typeof error.message === 'string') {
                        return error.message;
                    }
                    return error.statusText || 'Unknown error';
                })
                .reduce((prev, curr) => prev.concat(curr), [])
                .filter(message => !!message)
                .join(', ')
        );
    }
}