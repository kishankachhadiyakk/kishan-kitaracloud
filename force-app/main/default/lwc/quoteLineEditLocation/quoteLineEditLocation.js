// import { LightningElement, api } from 'lwc';
// export default class QuoteLineEditLocation extends LightningElement {
//      @api quoteId;


//      renderedCallback(){
//         console.log(quoteId+'==quoteId==');
//      }
// }

import { LightningElement, api } from 'lwc';

export default class QuoteLineEditLocation extends LightningElement {
    @api quoteId;
    @api quoteLineId;

    connectedCallback() {
        console.log('LWC Connected - Quote ID:', this.quoteId);
        console.log('LWC Connected - Quote Line ID:', this.quoteLineId);
    }

    renderedCallback() {
        console.log('LWC Rendered - Quote ID:', this.quoteId);
    }
    
}