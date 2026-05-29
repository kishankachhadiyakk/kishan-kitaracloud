import { LightningElement, api } from 'lwc';

export default class CustomToast extends LightningElement {
    @api title = '';
    @api message = '';
    @api duration = 30000; // 30 seconds
    
    isVisible = false;
    timeoutId;

    @api
    show() {
        this.isVisible = true;
        
        // Auto-hide after duration
        this.timeoutId = setTimeout(() => {
            this.hide();
        }, this.duration);
    }

    @api
    hide() {
        this.isVisible = false;
        if (this.timeoutId) {
            clearTimeout(this.timeoutId);
        }
    }

    handleClose() {
        this.hide();
    }

    disconnectedCallback() {
        if (this.timeoutId) {
            clearTimeout(this.timeoutId);
        }
    }
}