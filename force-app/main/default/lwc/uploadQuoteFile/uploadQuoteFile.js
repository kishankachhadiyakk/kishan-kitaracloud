import { LightningElement, api, track } from 'lwc';
import uploadQuote from '@salesforce/apex/CSVQuoteProcessor.processCSV';
import getFutureJobStatus from '@salesforce/apex/CSVQuoteProcessor.getFutureJobStatus';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';

export default class UploadQuoteFile extends LightningElement {
    @api recordId;
    @track fileData;
    @track errorMessage;
    @track isUploading = false;
    @track showDuplicateWarning = false;
    @track opportunityLink = '';
    @track opportunityName = '';
    @track progress = 0;
     polling;

    get isButtonDisabled() {
        return this.isUploading || this.showDuplicateWarning;
    }

    handleUploadFinished(event) {
        try {
            this.errorMessage = null;
            this.showDuplicateWarning = false;
            this.opportunityLink = '';
            this.opportunityName = '';

            const uploadedFiles = event.detail.files;
            if (uploadedFiles.length > 0) {
                const file = uploadedFiles[0];

                if (!file.name.endsWith('.csv')) {
                    this.showError('Please upload a CSV file');
                    return;
                }

                this.fileData = { documentId: file.documentId };
                this.showSuccess('File uploaded successfully. Click "Upload" to process.');
            }
        } catch (error) {
            console.error('Error in handleUploadFinished:', error);
            this.showError('Error uploading file: ' + error.message);
        }
    }

    handleUpload() {
        if (!this.fileData) {
            this.showError('Please upload a CSV file first.');
            return;
        }

        this.isUploading = true;
        this.errorMessage = null;
        this.showDuplicateWarning = false;

        uploadQuote({
            oppId: this.recordId,
            documentId: this.fileData.documentId
        })
        .then(result => {
    if (result.success) {

        this.progress = 10;
        this.startPolling();

        // this.dispatchEvent(
        //     new ShowToastEvent({
        //         title: 'Quote creation started',
        //         message: result.message || 'Quote creation is in progress.',
        //         variant: 'info',
        //         mode: 'sticky'
        //     })
        // );

    } else if (result.isDuplicateOtherOpp) {
        this.isUploading = false;
        this.showDuplicateWarning = true;
        this.opportunityLink = '/lightning/r/' + result.opportunityId + '/view';
        this.opportunityName = result.opportunityName;

    } else {
        this.isUploading = false;
        this.showError(result.errorMessage);
    }
})
    }

    showError(message) {
        this.errorMessage = message;
        this.showDuplicateWarning = false;
    }

    showSuccess(message) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: message,
                variant: 'success'
            })
        );
    }

    startPolling() {
    this.polling = setInterval(() => {
        this.checkStatus();
    }, 5000); // every 5 sec
}

checkStatus() {
    getFutureJobStatus()
    .then(status => {

        if (status === 'Queued') {
            this.progress = 10;
        } else if (status === 'Processing') {
            this.progress = 90;
        } else if (status === 'Completed') {
            this.progress = 100;
            clearInterval(this.polling);

            this.showSuccess('Quote created successfully');

            setTimeout(() => {
                this.dispatchEvent(new CloseActionScreenEvent());
            }, 1000);

        } else if (status === 'Failed') {
            clearInterval(this.polling);
            this.showError('Quote creation failed');
        }
    })
    .catch(error => {
        console.error('Polling error', error);
    });
}
}