import { LightningElement, api, track } from 'lwc';
import { CloseActionScreenEvent }       from 'lightning/actions';
import { ShowToastEvent }               from 'lightning/platformShowToastEvent';
import uploadAndGetVersionId            from '@salesforce/apex/QuoteDocuSignDirectUploadController.uploadAndGetVersionId';
import getDocuSignSendingUrl            from '@salesforce/apex/QuoteDocuSignDirectUploadController.getDocuSignSendingUrl';

export default class QuoteSendForSignatureAction extends LightningElement {

    @api recordId;

    @track showFilePicker    = true;
    @track isUploading       = false;
    @track errorMessage      = '';
    @track selectedFileName  = '';

    _selectedFile = null;   // holds the valid File object

    // ── Computed ──────────────────────────────────────────────────────────────
    get isContinueDisabled() {
        return !this._selectedFile;
    }

    // ── User clicks the dashed zone → triggers the hidden real file input ─────
    // This works 100% reliably because it IS a direct user gesture call stack
    handleZoneClick() {
        const input = this.template.querySelector('[data-id="fileInput"]');
        if (input) {
            input.value = '';        // reset so same file can be re-selected
            input.click();           // direct user gesture → browser allows this
        }
    }

    // ── File chosen from OS picker ────────────────────────────────────────────
    handleFileSelected(event) {
        const file = event.target.files && event.target.files[0];

        if (!file) return;

        // Validate PDF
        const isPdf = file.name.toLowerCase().endsWith('.pdf') ||
                      file.type === 'application/pdf';

        if (!isPdf) {
            this.errorMessage     = `"${file.name}" is not a PDF. Please select a PDF file only.`;
            this._selectedFile    = null;
            this.selectedFileName = '';
            // Reset input so user can pick again immediately
            event.target.value = '';
            return;
        }

        // Valid file
        this.errorMessage     = '';
        this._selectedFile    = file;
        this.selectedFileName = file.name;
    }

    // ── Continue button → upload then navigate ────────────────────────────────
    handleContinue() {
        if (!this._selectedFile) return;

        this.showFilePicker = false;
        this.isUploading    = true;

        const reader = new FileReader();
        reader.onload = () => {
            const base64 = reader.result.split(',')[1];
            this._uploadFile(base64, this._selectedFile.name);
        };
        reader.onerror = () => {
            this.isUploading    = false;
            this.showFilePicker = true;
            this.showToast('Error', 'Failed to read the file.', 'error');
        };
        reader.readAsDataURL(this._selectedFile);
    }

    // ── Upload via Apex → get CSRF-safe URL → navigate ────────────────────────
    _uploadFile(base64, fileName) {
        uploadAndGetVersionId({
            base64Data : base64,
            fileName   : fileName,
            quoteId    : this.recordId
        })
        .then(versionId => {
            return getDocuSignSendingUrl({
                quoteId   : this.recordId,
                versionId : versionId
            });
        })
        .then(safeUrl => {
            this.isUploading = false;
            // Full-page navigation with Apex-generated CSRF-safe URL
            window.location.href = safeUrl;
        })
        .catch(error => {
            this.isUploading    = false;
            this.showFilePicker = true;
            const msg = error?.body?.message || error?.message || 'Upload failed.';
            this.errorMessage = msg;
            this.showToast('Error', msg, 'error');
        });
    }

    // ── Cancel ────────────────────────────────────────────────────────────────
    handleCancel() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    // ── Helper ────────────────────────────────────────────────────────────────
    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}