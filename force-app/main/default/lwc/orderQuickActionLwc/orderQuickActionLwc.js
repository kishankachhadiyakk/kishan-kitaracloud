import { LightningElement, api, wire } from 'lwc';
import callMuleSoftAPI from '@salesforce/apex/OrderQuickActionController.callMuleSoftAPI';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { CurrentPageReference } from 'lightning/navigation';
 
export default class OrderQuickActionLwc extends LightningElement {
    @api recordId;
    loading = false;
    showConfirmationModal = true; // Show modal immediately when component loads

    @wire(CurrentPageReference)
    setCurrentPageReference(pageRef) {
        // Get the recordId from the page reference if it's available
        if (pageRef && pageRef.state && pageRef.state.recordId) {
            this.recordId = pageRef.state.recordId;
        }
    }

    connectedCallback() {
        // Don't call the API immediately anymore
        // The modal will show first and user can confirm
    }

    handleConfirm() {
        // User clicked Yes - proceed with API call
        this.showConfirmationModal = false;
        this.loading = true;
        
        callMuleSoftAPI({ orderId: this.recordId })
            .then(result => {
                if (result.startsWith('Error') || result.startsWith('Exception')) {
                    this.showToast('MuleSoft Error', result, 'error');
                } else {
                    this.showToast('MuleSoft Success', 'The order was created successfully On CMP, and the CMP Stag ID has been updated.', 'success');
                }
                this.closeAction();
            })
            .catch(error => {
                this.showToast('Error', error.body?.message || 'Unknown error', 'error');
                this.closeAction();
            })
            .finally(() => {
                this.loading = false;
            });
    }

    handleCancel() {
        // User clicked No - close the modal and redirect back to record
        this.showConfirmationModal = false;
        this.closeAction();
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    closeAction() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }
}