import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import checkIfClosedLostStage from '@salesforce/apex/LossReasonCaptureController.checkIfClosedLostStage';
import updateLossReasonDetails from '@salesforce/apex/LossReasonCaptureController.updateLossReasonDetails';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import STAGE_NAME_FIELD from '@salesforce/schema/Opportunity.StageName';

export default class LossReasonModal extends LightningElement {
    @api recordId;
    showModal = false;
    lossReasonDetails = '';
    currentStage;

    @wire(getRecord, { recordId: '$recordId', fields: [STAGE_NAME_FIELD] })
    wiredOpportunity({ error, data }) {
        if (data) {
            this.currentStage = getFieldValue(data, STAGE_NAME_FIELD);
            if (this.currentStage === 'Closed Lost') {
                this.evaluatePopupDisplay();
            } else {
                this.showModal = false;
            }
        } else if (error) {
            console.error('Error fetching Opportunity record:', error);
        }
    }

    async evaluatePopupDisplay() {
        try {
            const shouldShow = await checkIfClosedLostStage({ recordId: this.recordId });
            this.showModal = shouldShow;
        } catch (error) {
            console.error('Error in Apex check:', error);
        }
    }

    handleInputChange(event) {
        this.lossReasonDetails = event.target.value;
    }

    async handleSave() {
        // Validate textarea input
        const textarea = this.template.querySelector('lightning-textarea');
        if (!textarea.checkValidity()) {
            textarea.reportValidity();
            return;
        }

        try {
            await updateLossReasonDetails({
                opportunityId: this.recordId,
                lossReasonDetails: this.lossReasonDetails
            });

            this.showModal = false;

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'Loss reason details saved successfully.',
                    variant: 'success'
                })
            );
            window.location.reload();
            
        } catch (error) {
            console.error('Error saving loss reason details:', error);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: error.body?.message || 'An error occurred while saving',
                    variant: 'error'
                })
            );
        }
    }
}