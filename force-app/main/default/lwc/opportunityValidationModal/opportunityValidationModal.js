import { LightningElement, api, track } from 'lwc';

    export default class OpportunityValidationModal extends LightningElement {
        @api name = ''; // Name field
        @api email = ''; // Email field
        @api showPopup = false; // Controls modal visibility
    
        @track errorMessage = '';
    
        connectedCallback() {
            this.showPopup = true; // Show modal when loaded
        }
    
        handleNameChange(event) {
            this.name = event.target.value;
        }
    
        handleEmailChange(event) {
            this.email = event.target.value;
        }
    
        handleSave() {
            if (!this.name || !this.email) {
                this.errorMessage = 'Both fields are required!';
                return;
            }
            this.errorMessage = '';
    
            // Send data back to Flow
            this.dispatchEvent(new CustomEvent('save', {
                detail: { name: this.name, email: this.email }
            }));
    
            this.showPopup = false; // Hide modal after saving
        }
    
        handleCancel() {
            this.dispatchEvent(new CustomEvent('cancel'));
            this.showPopup = false;
        }
    }