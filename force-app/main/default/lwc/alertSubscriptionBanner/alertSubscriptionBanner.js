import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import SUBSCRIPTION_TERM from '@salesforce/schema/SBQQ__Quote__c.SBQQ__SubscriptionTerm__c';

export default class AlertSubscriptionBanner extends LightningElement {
    @api recordId;
    showBanner = false;

    @wire(getRecord, { recordId: '$recordId', fields: [SUBSCRIPTION_TERM] })
    quote({ data }) {
        if (data) {
            const term = getFieldValue(data, SUBSCRIPTION_TERM);

            if (term && term !== 36 && term !== 60) {
                this.showBanner = true;
            } else {
                this.showBanner = false;
            }
        }
    }
}