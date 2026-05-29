import { LightningElement, track, api } from 'lwc';
import uploadFileToGenTemplate from '@salesforce/apex/DocuSignUploadController.uploadFileToGenTemplate';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';

export default class DocusignUpload extends NavigationMixin(LightningElement) {
    @api recordId; // The Quote Id
    @track fileData;
    isDisabled = true;
    loading = false;
    error;

    handleFileChange(event) {
        if (event.target.files.length > 0) {
            let file = event.target.files[0];
            let reader = new FileReader();
            reader.onload = () => {
                let base64 = reader.result.split(',')[1];
                this.fileData = {
                    filename: file.name,
                    base64: base64
                };
                this.isDisabled = false;
            };
            reader.readAsDataURL(file);
        }
    }

    handleSave() {
        if (!this.fileData) return;
        this.loading = true;

        uploadFileToGenTemplate({
            genTemplateId: this.recordId, // or pass GenTemplate Id if required
            fileName: this.fileData.filename,
            base64Data: this.fileData.base64
        })
        .then(() => {
            this.error = null;
            this.loading = false;

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'File uploaded successfully',
                    variant: 'success'
                })
            );

            // ✅ Navigate to DocuSign VF page after upload
            const vfPageUrl = '/apex/DocusignUploadDocument?Id=' + this.recordId;
            this[NavigationMixin.Navigate]({
                type: 'standard__webPage',
                attributes: {
                    url: vfPageUrl
                }
            });

            this.fileData = null;
            this.isDisabled = true;
        })
        .catch(error => {
            this.loading = false;
            this.error = error.body.message;
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error uploading file',
                    message: this.error,
                    variant: 'error'
                })
            );
        });
    }
}