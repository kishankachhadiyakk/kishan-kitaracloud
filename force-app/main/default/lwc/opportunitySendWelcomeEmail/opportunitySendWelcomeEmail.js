import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import sendEmailApex from '@salesforce/apex/SendEmailtoWelcomeEmailContact.sendEmailtocontact';
import { getRecord } from 'lightning/uiRecordApi';
import CC_ADDRESS from '@salesforce/label/c.WelcomeEmail_CCAddress';
import TEMPLATE_NAME from '@salesforce/label/c.WelcomeEmail_TemplateName';

// Fields to query from Opportunity
const FIELDS = [
    'Opportunity.Welcome_Email_Contact__c',
    'Opportunity.Welcome_Email_Contact__r.Email',
    'Opportunity.Owner.Email'
];

export default class OpportunitySendWelcomeEmail extends LightningElement {
    @api recordId;
    showModal = true;
    contactId;
    contactEmail;
    ownerEmail;

    connectedCallback() {
        const style = document.createElement('style');
        style.innerHTML = `
                .slds-modal__container {
                    max-width: fit-content !important;
                    width: fit-content !important;
                }
            `;
        document.head.appendChild(style);
    }

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredOpportunity({ error, data }) {
        if (data) {
            this.contactId = data.fields.Welcome_Email_Contact__c.value;
            this.contactEmail = data.fields.Welcome_Email_Contact__r?.value?.fields?.Email?.value;
            this.ownerEmail = data.fields.Owner?.value?.fields?.Email?.value;
        } else if (error) {
            this.showToast('Error', 'Failed to retrieve opportunity data.', 'error');
        }
    }

    handleYesClick() {
        if (this.contactId && this.contactEmail) {

            try {
                sendEmailApex({ ccAddress: CC_ADDRESS,
                ccAddress1: this.ownerEmail,
                senderAddress: CC_ADDRESS,
                emailTemplateName: TEMPLATE_NAME,
                contactId: this.contactId,
                oppId: this.recordId });

                this.showToast('Success', 'Welcome Email sent successfully.', 'success');
                this.dispatchEvent(new CloseActionScreenEvent());
            } catch (error) {
                this.showToast('Error', error.body?.message || 'An error occurred', 'error');
            }
        } else {
            this.showToast('Warning', 'Contact or Contact Email is missing. Email was not sent.', 'warning');
        }
    }

    handleNoClick() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({
            title,
            message,
            variant
        }));
    }
}