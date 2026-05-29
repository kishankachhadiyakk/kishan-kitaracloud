import { LightningElement, api } from 'lwc';
import applyDiscount from '@salesforce/apex/QuoteDiscountHandler.applyDiscount';

export default class QuoteDiscountUpdater extends LightningElement {
    @api recordId; // Passed from VF page
    
    connectedCallback() {
        this.runUpdate();
    }

    runUpdate() {
        applyDiscount({ quoteId: this.recordId })
            .then(result => {
                if (result === 'SUCCESS') {
                    // ✅ Redirect back to QLE after update
                    window.location.href = '/apex/SBQQ__sb?id=' + this.recordId;
                } else {
                    console.error(result);
                }
            })
            .catch(error => {
                console.error('Error: ', error);
            });
    }
}