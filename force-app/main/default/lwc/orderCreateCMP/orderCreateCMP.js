import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import sendOrderToCMP from '@salesforce/apex/CMPIntegrationAction.SendOrdertoCMPInt';
import { CloseActionScreenEvent } from 'lightning/actions';
import { getRecord } from 'lightning/uiRecordApi';

export default class OrderCreateCMP extends LightningElement {
    @api recordId;
    isLoading = false;
    
    // Get the shipping country from the order record
    @wire(getRecord, { 
        recordId: '$recordId', 
        fields: ['Order.ShippingCountry'] 
    })
    orderRecord;
    
    get shippingCountry() {
        return this.orderRecord.data ? 
            this.orderRecord.data.fields.ShippingCountry.value : '';
    }
    
    connectedCallback(){
        const style = document.createElement('style');
        style.innerHTML = `
            .slds-modal__container {
                //max-width: 90% !important;
                //width: 90% !important;
            }
        `;
        document.head.appendChild(style);
    };
    handleSendToCMP() {
        if (!this.recordId) {
            this.showToast('Error', 'No Order ID found', 'error');
            return;
        }
        
        this.isLoading = true;
        // Create the request object matching the Apex Request class
        const request = {
            OrderId: this.recordId,
            shippingCountry: this.shippingCountry
        };
        
        // Call the Apex method
        sendOrderToCMP({ orderId: this.recordId, shippingCountry: this.shippingCountry })
            .then(() => {
                this.showToast('Success', 'Order sent to CMP successfully', 'success');
                this.dispatchEvent(new CloseActionScreenEvent());
            })
            .catch(error => {
                console.error('Error sending order to CMP:', error);
                this.showToast('Error', 'Failed to send order to CMP: ' + this.reduceError(error), 'error');
            })
            .finally(() => {
                this.isLoading = false;
            });
    }
    
    handlecancelclick(){
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    showToast(title, message, variant) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(evt);
    }
    
    // Helper method to extract meaningful error messages
    reduceError(error) {
        if (typeof error === 'string') {
            return error;
        }
        
        // UI API read errors
        if (Array.isArray(error.body)) {
            return error.body.map(e => e.message).join(', ');
        }
        
        // UI API DML, Apex and network errors
        else if (error.body && typeof error.body.message === 'string') {
            return error.body.message;
        }
        
        // JS errors
        else if (typeof error.message === 'string') {
            return error.message;
        }
        
        // Unknown error shape
        return 'Unknown error';
    }
}