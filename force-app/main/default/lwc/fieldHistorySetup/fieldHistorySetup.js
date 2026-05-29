import { LightningElement, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getSObjectNames from '@salesforce/apex/FlowGeneratorController.getSObjectNames';
import createFlow from '@salesforce/apex/FlowGeneratorController.createFlow';

export default class TriggerGenerator extends LightningElement {
    @track sobjectOptions = [];
    @track selectedObject = '';
    @track isLoading = false;
    @track resultMessage = '';

    @wire(getSObjectNames)
    wiredSObjects({ error, data }) {
        if (data) {
            this.sobjectOptions = data.map(objName => ({
                label: objName,
                value: objName
            }));
        } else if (error) {
            this.showToast('Error', error.body.message, 'error');
        }
    }

    handleSelection(event) {
        this.selectedObject = event.detail.value;
    }

    async handleGenerate() {
        if (!this.selectedObject) {
            this.showToast('Warning', 'Please select an object', 'warning');
            return;
        }

        this.isLoading = true;
        this.resultMessage = '';
        try {
            //const result = await createTrigger({ objectName: this.selectedObject });
            const result = await createFlow({ objectName: this.selectedObject });
            this.resultMessage = result;
            
            // Check if the result indicates trigger already exists
            if (result && result.toLowerCase().includes('trigger already exists')) {
                this.showToast('Warning', result, 'warning');
            } else {
                this.showToast('Success', result, 'success');
            }
        } catch (error) {
            const message = error.body?.message || 'Unknown error occurred';
            this.resultMessage = message;
            this.showToast('Error', message, 'error');
        } finally {
            this.isLoading = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({
            title,
            message,
            variant
        }));
    }
}