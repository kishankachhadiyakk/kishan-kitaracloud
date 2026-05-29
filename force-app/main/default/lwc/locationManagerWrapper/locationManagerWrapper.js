import { LightningElement, api, track } from 'lwc';

export default class LocationManagerWrapper extends LightningElement {
    @api recordId; // For edit mode
    @api accountId; // For create mode with pre-populated account
    @api key;
    @track showModal = false;
    @track mode = 'create'; // 'create' or 'edit'

    connectedCallback() {
        if (this.accountId && !this.recordId) {
            this.mode = 'create';
            this.showModal = true;
        } else if (this.recordId && !this.accountId) {
            this.mode = 'edit';
            this.showModal = true;
        } else if(!this.accountId && !this.recordId) {
            this.mode = 'create';
            this.showModal = true;
        }else {
            this.mode = this.recordId ? 'edit' : 'create';
        }
    }


    renderedCallback() {
        console.log('accountid in wrapper class', this.accountId);
    }

    @api
    openModal(modalMode = 'create', accountId = null, recordId = null) {
        this.mode = modalMode;
        this.accountId = accountId;
        this.recordId = recordId;
        this.showModal = true;
    }

    @api
    closeModal() {
        this.showModal = false;
    }

    handleCancel() {
        this.mode = '';
        //if (this.mode === 'create') {
            this.showModal = false;
            this.closeModal();
            // Dispatch event to parent component
            this.dispatchEvent(new CustomEvent('cancel'));
        // } else{
        //     window.location.href = '/'+this.recordId;
        // }

    }

    handleSave() {
        this.closeModal();
        // Dispatch event to parent component to refresh data
        this.dispatchEvent(new CustomEvent('save', {
            detail: {
                mode: this.mode,
                recordId: this.recordId
            }
        }));
    }

    get modalTitle() {
        return this.mode === 'edit' ? 'Edit Location' : 'New Location';
    }
}