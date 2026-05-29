import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';

export default class LocationActionButtons extends LightningElement {
    @api accountId; // Optional: pre-populate account for new locations
    @track isModalOpen = false;
    @track modalMode = 'create';
    @track selectedRecordId = null;

    // Handle New Location button click
    handleNewLocation() {
        this.modalMode = 'create';
        this.selectedRecordId = null;
        this.isModalOpen = true;
    }

    // Handle Edit Location button click (can be called from parent)
    @api
    handleEditLocation(recordId) {
        this.modalMode = 'edit';
        this.selectedRecordId = recordId;
        this.isModalOpen = true;
    }

    // Handle modal close
    handleModalCancel() {
        this.isModalOpen = false;
        this.resetModalState();
    }

    // Handle successful save
    handleModalSave(event) {
        this.isModalOpen = false;
        
        const { mode, recordId } = event.detail;
        const action = mode === 'edit' ? 'updated' : 'created';
        
        // Show success message
        this.dispatchEvent(new ShowToastEvent({
            title: 'Success',
            message: `Location ${action} successfully`,
            variant: 'success'
        }));

        // Dispatch custom event to refresh parent list view
        this.dispatchEvent(new CustomEvent('locationchange', {
            detail: {
                action: action,
                recordId: recordId
            }
        }));

        this.resetModalState();
    }

    resetModalState() {
        this.modalMode = 'create';
        this.selectedRecordId = null;
    }

    get newButtonLabel() {
        return 'New Location';
    }

    get isCreateMode() {
        return this.modalMode === 'create';
    }

    get isEditMode() {
        return this.modalMode === 'edit';
    }
}