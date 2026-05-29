import { LightningElement, api, track } from 'lwc';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import getLatestQuotePdfVersionId
    from '@salesforce/apex/QuoteContractESignCtrl.getLatestQuotePdfVersionId';

import getDocuSignSendingUrl
    from '@salesforce/apex/QuoteContractESignCtrl.getDocuSignSendingUrl';

export default class QuoteContractESign extends LightningElement {

    // ─────────────────────────────────────────────────────────────
    // Properties
    // ─────────────────────────────────────────────────────────────

    _recordId;
    hasStarted = false;

    @track isLoading = true;
    @track errorMessage = '';

    // ─────────────────────────────────────────────────────────────
    // Record Id Setter
    // Quick Action recordId is injected AFTER connectedCallback
    // ─────────────────────────────────────────────────────────────

    @api
    set recordId(value) {

        this._recordId = value;

        // Prevent duplicate execution
        if (value && !this.hasStarted) {

            this.hasStarted = true;

            // Start auto DocuSign process
            this.startProcess();
        }
    }

    get recordId() {
        return this._recordId;
    }

    // ─────────────────────────────────────────────────────────────
    // Main Process
    // 1. Get latest Quote PDF
    // 2. Generate CSRF-safe DocuSign URL
    // 3. Redirect to DocuSign
    // ─────────────────────────────────────────────────────────────

    startProcess() {

        console.log('Quote Id => ', this.recordId);

        getLatestQuotePdfVersionId({
            quoteId: this.recordId
        })

        .then(versionId => {

            console.log('Latest Version Id => ', versionId);

            return getDocuSignSendingUrl({
                quoteId: this.recordId,
                versionId: versionId
            });
        })

        .then(url => {

            console.log('DocuSign URL => ', url);

            this.isLoading = false;

            // Redirect to DocuSign Sending Page
            window.location.href = url;
        })

        .catch(error => {

            this.isLoading = false;

            console.error('Error => ', error);

            const msg =
                error?.body?.message ||
                error?.message ||
                'Failed to open DocuSign';

            this.errorMessage = msg;

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: msg,
                    variant: 'error'
                })
            );

            // Close quick action modal
            this.dispatchEvent(
                new CloseActionScreenEvent()
            );
        });
    }
}