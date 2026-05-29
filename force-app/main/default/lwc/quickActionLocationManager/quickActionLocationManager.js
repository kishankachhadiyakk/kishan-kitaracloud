import { LightningElement, api, wire ,track} from 'lwc';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getRecord } from 'lightning/uiRecordApi';
import ID_FIELD from '@salesforce/schema/Account.Id';


export default class QuickActionLocationManager extends LightningElement {
    @api recordId; // This will be the Account ID from the Quick Action context
    @track wireRecordId;
    @wire(getRecord, { recordId: '$recordId', fields: [ID_FIELD] })
    wiredRecord({ error, data }) {
        if (data) {
            this.wireRecordId = data.id || data.fields?.Id?.value;
            console.log('✅ recordId via @wire:', this.recordId);
        } else if (error) {
            console.error('⚠️ error getting recordId via @wire:', error);
        }
    }

    connectedCallback() {
        console.log('Quick Action Component loaded');
        this.debugInfo = `Account ID: ${this.recordId}`;
    }

    handleCancel() {
        // Close the Quick Action modal
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    handleSave(event) {
        const { recordId } = event.detail;

        // Show success message
        this.dispatchEvent(new ShowToastEvent({
            title: 'Success',
            message: 'Location created successfully',
            variant: 'success'
        }));

        // Close the Quick Action modal
        this.dispatchEvent(new CloseActionScreenEvent());

        // Optional: Navigate to the new record
        if (recordId) {
            // You can add navigation logic here if needed
        }
    }
}