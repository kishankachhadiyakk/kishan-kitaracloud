// gmailImporter.js
import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import processGmailEmails from '@salesforce/apex/GmailAPIController.processGmailEmails';

export default class GmailImporter extends LightningElement {
    @track startDate;
    @track endDate;
    @track isLoading = false;
    @track results = {
        tasksCreated: 0,
        emailsImported: 0
    };
    @track hasResults = false;

    handleStartDateChange(event) {
        this.startDate = event.target.value;
    }

    handleEndDateChange(event) {
        this.endDate = event.target.value;
    }

    validateDates() {
        if (!this.startDate) {
            this.showToast('Error', 'Please select a start date', 'error');
            return false;
        }
        
        if (!this.endDate) {
            this.showToast('Error', 'Please select an end date', 'error');
            return false;
        }
        
        const start = new Date(this.startDate);
        const end = new Date(this.endDate);
        
        if (start > end) {
            this.showToast('Error', 'Start date must be before end date', 'error');
            return false;
        }
        
        // If date range is more than 30 days, warn user
        const dayDiff = (end - start) / (1000 * 60 * 60 * 24);
        if (dayDiff > 30) {
            this.showToast('Warning', 'Date range is greater than 30 days.', 'warning');
        }
        
        return true;
    }

    handleImportEmails() {
        if (!this.validateDates()) {
            return;
        }
        
        this.isLoading = true;
        
        processGmailEmails({ startDate: this.startDate, endDate: this.endDate })
            .then(result => {
                this.hasResults = true;
                this.showToast('Success', `Successfully imported tasks`, 'success');
            })
            .catch(error => {
                console.error('Error importing emails:', error);
                this.showToast('Error', 'Error importing emails: ' + this.reduceError(error), 'error');
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    reduceError(error) {
        if (typeof error === 'string') {
            return error;
        }
        
        if (Array.isArray(error.body)) {
            return error.body.map(e => e.message).join(', ');
        } else if (typeof error.body.message === 'string') {
            return error.body.message;
        }
        
        return 'Unknown error';
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }
}