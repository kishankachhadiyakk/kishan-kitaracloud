import { LightningElement, api, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import getAmendedContractsForAccount from '@salesforce/apex/ContractUtil.getAmendedContractsForAccount';
import getAmendedContractsForOpportunity from '@salesforce/apex/ContractUtil.getAmendedContractsForOpportunity';

export default class ContractAmendmentAlert extends LightningElement {
    @api recordId;

    amendedContracts = [];
    objectApiName;

    get showComponent() {
        return this.amendedContracts.length > 0;
    }

    @wire(CurrentPageReference)
    pageRef(pageRef) {
        if (pageRef?.attributes?.objectApiName) {
            this.objectApiName = pageRef.attributes.objectApiName;
            this.loadContracts();
        }
    }

    loadContracts() {
        if (!this.recordId || !this.objectApiName) return;

        if (this.objectApiName === 'Account') {
            this.fetchForAccount();
        } else if (this.objectApiName === 'Opportunity') {
            this.fetchForOpportunity();
        }
    }

    fetchForAccount() {
        getAmendedContractsForAccount({ accountId: this.recordId })
            .then((data) => {
                this.amendedContracts = this.mapContracts(data);
            })
            .catch((error) => {
                console.error('Error loading contracts for Account:', error);
            });
    }

    fetchForOpportunity() {
        getAmendedContractsForOpportunity({ opportunityId: this.recordId })
            .then((data) => {
                this.amendedContracts = this.mapContracts(data);
            })
            .catch((error) => {
                console.error('Error loading contracts for Opportunity:', error);
            });
    }

    mapContracts(data) {
        if (!data?.length) return [];
        return data.map((contract) => ({
            id: contract.Id,
            label: contract.ContractNumber || contract.Id,
            url: `/lightning/r/Contract/${contract.Id}/view`
        }));
    }
}