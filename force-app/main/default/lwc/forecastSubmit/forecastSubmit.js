import { LightningElement, track } from 'lwc';
import sendEmailtoForecastManager from '@salesforce/apex/ForecastSubmitCtrl.sendForecastEmail';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ForecastSubmit extends LightningElement {
    @track noteValue = '';
    @track isModalOpen = false;
    @track showError = false;
    @track errorMessage = '';
    @track isSending = false;

    // Open the modal
    openModal() {
        this.isModalOpen = true;
        this.noteValue = '';
        this.showError = false;
        this.errorMessage = '';
    }

    // Close the modal
    closeModal() {
        this.isModalOpen = false;
        this.noteValue = '';
        this.showError = false;
        this.errorMessage = '';
    }

    // Handle note field change
    handleNoteChange(event) {
        this.noteValue = event.target.value;
        // Clear error when user starts typing
        if(this.showError && this.noteValue.trim()) {
            this.showError = false;
            this.errorMessage = '';
        }
    }

    // Handle Send button click
    handleSendClick() {
        // Validate that notes field is not empty
        if(!this.noteValue || this.noteValue.trim() === '') {
            this.showError = true;
            this.errorMessage = 'Please enter notes before sending the notification.';
            return;
        }

        // Disable send button to prevent multiple submissions
        this.isSending = true;

        // Call Apex method
        sendEmailtoForecastManager({ userNote: this.noteValue })
            .then((result) => {
                console.log(JSON.stringify(result));
                
                if(result === 'Success') {
                    // Show success toast
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Success',
                        message: 'Notification has been sent to your Manager',
                        variant: 'success',
                        mode: 'dismissable'
                    }));
                    
                    // Close modal and reset
                    this.closeModal();
                } else {
                    // Show warning toast
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Warning',
                        message: result,
                        variant: 'warning',
                        mode: 'dismissable'
                    }));
                }
            })
            .catch(error => {
                console.log('error: ' + JSON.stringify(error));
                
                // Show error toast
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: 'An error occurred while sending the notification. Please try again.',
                    variant: 'error',
                    mode: 'dismissable'
                }));
            })
            .finally(() => {
                // Re-enable send button
                this.isSending = false;
            });
    }
}