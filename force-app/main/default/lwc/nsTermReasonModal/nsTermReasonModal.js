import { LightningElement, api, wire } from 'lwc';
import { getRecord, updateRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import PAYMENT_TERMS from '@salesforce/schema/SBQQ__Quote__c.SBQQ__PaymentTerms__c';
import BILLING_FREQ from '@salesforce/schema/SBQQ__Quote__c.SBQQ__BillingFrequency__c';
import RENEWAL_TERM from '@salesforce/schema/SBQQ__Quote__c.SBQQ__RenewalTerm__c';
import BILLING_FREQ_REASON from '@salesforce/schema/SBQQ__Quote__c.Billing_Frequency_Reason__c';
import PAYMENT_TERM_REASON from '@salesforce/schema/SBQQ__Quote__c.Payment_Term_Reason__c';
import RENEWAL_TERM_REASON from '@salesforce/schema/SBQQ__Quote__c.Renewal_Term_Reason__c';
import QUOTE_ID from '@salesforce/schema/SBQQ__Quote__c.Id';

const FIELDS = [PAYMENT_TERMS, BILLING_FREQ, RENEWAL_TERM, BILLING_FREQ_REASON, PAYMENT_TERM_REASON, RENEWAL_TERM_REASON];

export default class NsTermReasonModal extends LightningElement {
    @api recordId;

    showModal = false;
    currentReason = '';
    activeReasonType = ''; // 'billing', 'payment', or 'renewal'

    paymentTerms;
    billingFrequency;
    renewalTerm;
    
    billingFrequencyReason = '';
    paymentTermReason = '';
    renewalTermReason = '';

    // Track previous values
    previousPaymentTerms;
    previousBillingFrequency;
    previousRenewalTerm;

    isFirstLoad = true;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredQuote({ data, error }) {
        if (error) {
            this.showToast('Error', 'Unable to load Quote details.', 'error');
            return;
        }

        if (data) {
            const currentPaymentTerms = data.fields.SBQQ__PaymentTerms__c?.value;
            const currentBillingFrequency = data.fields.SBQQ__BillingFrequency__c?.value;
            const currentRenewalTerm = data.fields.SBQQ__RenewalTerm__c?.value;

            this.paymentTerms = currentPaymentTerms;
            this.billingFrequency = currentBillingFrequency;
            this.renewalTerm = currentRenewalTerm;
            
            this.billingFrequencyReason = data.fields.Billing_Frequency_Reason__c?.value || '';
            this.paymentTermReason = data.fields.Payment_Term_Reason__c?.value || '';
            this.renewalTermReason = data.fields.Renewal_Term_Reason__c?.value || '';

            if (!this.isFirstLoad) {
                // Check each field individually for changes and non-standard values
                if (this.previousBillingFrequency !== currentBillingFrequency && 
                    this.billingFrequency && this.billingFrequency !== 'Annually') {
                    this.openModalFor('billing');
                } else if (this.previousPaymentTerms !== currentPaymentTerms && 
                           this.paymentTerms && this.paymentTerms !== 'Net 30') {
                    this.openModalFor('payment');
                } else if (this.previousRenewalTerm !== currentRenewalTerm && 
                           this.renewalTerm !== null && this.renewalTerm !== undefined && this.renewalTerm !== 12) {
                    this.openModalFor('renewal');
                }
            }

            this.previousPaymentTerms = currentPaymentTerms;
            this.previousBillingFrequency = currentBillingFrequency;
            this.previousRenewalTerm = currentRenewalTerm;

            this.isFirstLoad = false;
        }
    }

    openModalFor(type) {
        this.activeReasonType = type;
        
        switch(type) {
            case 'billing':
                this.currentReason = this.billingFrequencyReason;
                break;
            case 'payment':
                this.currentReason = this.paymentTermReason;
                break;
            case 'renewal':
                this.currentReason = this.renewalTermReason;
                break;
        }
        
        this.showModal = true;
    }

    get modalTitle() {
        switch(this.activeReasonType) {
            case 'billing':
                return 'Non-Standard Billing Frequency — Reason';
            case 'payment':
                return 'Non-Standard Payment Terms — Reason';
            case 'renewal':
                return 'Non-Standard Renewal Term — Reason';
            default:
                return 'Non-Standard Term — Reason';
        }
    }

    get reasonLabel() {
        switch(this.activeReasonType) {
            case 'billing':
                return 'Billing Frequency Reason';
            case 'payment':
                return 'Payment Term Reason';
            case 'renewal':
                return 'Renewal Term Reason';
            default:
                return 'Reason';
        }
    }

    get reasonPlaceholder() {
        switch(this.activeReasonType) {
            case 'billing':
                return 'Insert reason for the non-standard billing frequency.';
            case 'payment':
                return 'Insert reason for the non-standard payment term.';
            case 'renewal':
                return 'Insert reason for the non-standard renewal term.';
            default:
                return 'Insert reason for the selected non-standard term.';
        }
    }

    handleReasonChange(event) {
        this.currentReason = event.target.value;
    }

    handleSave() {
        if (!this.currentReason || !this.currentReason.trim()) {
            this.showToast('Validation', 'Reason is required for non-standard terms.', 'warning');
            return;
        }

        const fields = {};
        fields[QUOTE_ID.fieldApiName] = this.recordId;

        // Update the appropriate reason field based on activeReasonType
        switch(this.activeReasonType) {
            case 'billing':
                fields[BILLING_FREQ_REASON.fieldApiName] = this.currentReason.trim();
                break;
            case 'payment':
                fields[PAYMENT_TERM_REASON.fieldApiName] = this.currentReason.trim();
                break;
            case 'renewal':
                fields[RENEWAL_TERM_REASON.fieldApiName] = this.currentReason.trim();
                break;
        }

        updateRecord({ fields })
            .then(() => {
                this.showModal = false;
                this.showToast('Success', 'Non-standard term reason saved successfully.', 'success');
                eval("$A.get('e.force:refreshView').fire();");
            })
            .catch((err) => {
                this.showToast('Error', err?.body?.message || 'Unable to save reason.', 'error');
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}