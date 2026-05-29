import { LightningElement, api, wire } from 'lwc';
import { getRecord } from 'lightning/uiRecordApi';
import getQuoteLineIssues from '@salesforce/apex/QuoteUtil.getQuoteLineIssues';

const QUOTE_FIELDS = [
    'SBQQ__Quote__c.Id',
    'SBQQ__Quote__c.Approval_Require__c',
    'SBQQ__Quote__c.SBQQ__BillingFrequency__c',
    'SBQQ__Quote__c.SBQQ__PaymentTerms__c',
    'SBQQ__Quote__c.SBQQ__RenewalTerm__c',
    'SBQQ__Quote__c.SBQQ__CustomerDiscount__c',
    'SBQQ__Quote__c.SBQQ__SubscriptionTerm__c',
    'SBQQ__Quote__c.SBQQ__Opportunity2__r.Type'
];

export default class QuoteApprovalReasons extends LightningElement {
    @api recordId;

    quoteData;
    approvalReasons = [];

    // Show component ONLY when approval is required
    get showComponent() {
        return this.quoteData?.Approval_Require__c?.value === true;
    }

    // Used by template
    get hasReasons() {
        return this.approvalReasons.length > 0;
    }

    @wire(getRecord, { recordId: '$recordId', fields: QUOTE_FIELDS })
    wiredQuote({ error, data }) {
        if (data) {
            this.quoteData = data.fields;
            this.approvalReasons = [];

            this.checkApprovalReasons();
            this.checkQuoteLines();
        } else if (error) {
            // eslint-disable-next-line no-console
            console.error('Error loading quote:', error);
        }
    }

    // -----------------------------
    // Quote-level approval checks
    // -----------------------------
    checkApprovalReasons() {
        const reasons = [];

        // Billing Frequency
        const billingFrequency = this.getFieldValue('SBQQ__BillingFrequency__c');
        if (billingFrequency && billingFrequency !== 'Annually' && billingFrequency !== 'Upfront') {
            reasons.push({
                id: 'billing',
                reason: `Billing Frequency "${billingFrequency}" is non-standard and requires approval.`
            });
        }

        // Payment Terms
        const paymentTerms = this.getFieldValue('SBQQ__PaymentTerms__c');
        if (paymentTerms && paymentTerms !== 'Net 30') {
            reasons.push({
                id: 'payment',
                reason: `Payment Terms "${paymentTerms}" is non-standard and requires approval.`
            });
        }

        // Renewal Term
        const renewalTerm = this.getFieldValue('SBQQ__RenewalTerm__c');
        if (renewalTerm !== null && renewalTerm !== 12) {
            reasons.push({
                id: 'renewal',
                reason: `Renewal Term ${renewalTerm} is non-standard and requires approval.`
            });
        }

        // Customer Discount
        const customerDiscount = this.getFieldValue('SBQQ__CustomerDiscount__c');
        if (customerDiscount > 45) {
            reasons.push({
                id: 'discount',
                reason: `Customer Discount ${customerDiscount}% exceeds the maximum allowed discount and requires approval.`
            });
        }

        // Subscription Term
        const subscriptionTerm = this.getFieldValue('SBQQ__SubscriptionTerm__c');
        if (
            subscriptionTerm &&
            ![36, 48, 60].includes(subscriptionTerm)
        ) {
            reasons.push({
                id: 'subterm',
                reason: `Quote Subscription Term ${subscriptionTerm} is non-standard and requires approval.`
            });
        }

        // Opportunity Type
        const oppType =
            this.quoteData?.SBQQ__Opportunity2__r?.value?.fields?.Type?.value;

        if (oppType === 'Renewal') {
            reasons.push({
                id: 'opptype',
                reason: 'Opportunity Type is "Renewal" which requires approval.'
            });
        }

        this.approvalReasons = reasons;
    }

    // ----------------------------------
    // Quote Line–level approval checks
    // ----------------------------------
    async checkQuoteLines() {
        try {
            // Do NOT evaluate quote lines if approval is not required
            if (!this.showComponent) {
                return;
            }

            const lineIssues = await getQuoteLineIssues({
                quoteId: this.recordId
            });

            if (lineIssues?.length) {
                const lineReasons = lineIssues.map((issue, index) => ({
                    id: `line-${index}`,
                    reason: issue
                }));

                this.approvalReasons = [
                    ...this.approvalReasons,
                    ...lineReasons
                ];
            }
        } catch (error) {
            // eslint-disable-next-line no-console
            console.error('Error checking quote lines:', error);
        }
    }

    // Utility
    getFieldValue(fieldName) {
        return this.quoteData?.[fieldName]?.value;
    }
}