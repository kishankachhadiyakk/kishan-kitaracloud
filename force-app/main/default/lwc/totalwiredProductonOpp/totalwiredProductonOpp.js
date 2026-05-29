import { LightningElement, api, wire, track } from 'lwc';
import getQuoteLineItems from '@salesforce/apex/LocationProductController.getQuoteLineItems';

export default class TotalwiredProductonOpp extends LightningElement {
    @api recordId; 
    @track locationSummaries = [];
    @track error;
    @track isLoading = true;

    @wire(getQuoteLineItems, { opportunityId: '$recordId' })
    wiredQuoteLineItems({ error, data }) {
        this.isLoading = true;
        
        if (data) {
            this.processQuoteLineItems(data);
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.locationSummaries = [];
        }
        
        this.isLoading = false;
    }

    processQuoteLineItems(quoteLineItems) {
        // Map to store products by location
        const locationMap = new Map();
        
        quoteLineItems.forEach(qli => {
            const location = qli.Locations__c || 'Unspecified';
            const locationname = qli.Location_Name__c;
            const productCode = qli.SBQQ__ProductCode__c;
            const productName = qli.SBQQ__ProductName__c;
            const quantity = qli.SBQQ__Quantity__c || 0;
            console.log('quantity@@=' + quantity +' ' +  productCode);
            // Initialize location if it doesn't exist
            if (!locationMap.has(location)) {
                locationMap.set(location, {
                    location: location,
                    locationname: locationname,
                    essentialModelA: 0,
                    nwa1000: 0,
                    nwa1050: 0,
                    nwa1100: 0,
                    nsw200: 0,
                    nsw250: 0,
                    nsw1000: 0,
                    nse1000: 0,
                    essentialModelB:0,
                    essentialModelC: 0,
                    ADVModelB: 0,
                    ADVModelC: 0,
                    productNameNSW1000: '',
                    productNameESSA: '',
                    productNameNWA1000: '',
                    productNameNWA1050: '',
                    productNameNWA1100: '',
                    productNameNSW200:'',
                    productNameNSW250: '',
                    productNameNSe1000: '',
                    productNameESSB: '',
                    productNameESSC: '',
                    productNameADVB: '',
                    productNameADVC: '',
                    availableWiredPorts: 0,
                    hasEssentialModelA: false,
                    hasEssentialModelB: false,
                    hasEssentialModelC: false,
                    hasADVB: false,
                    hasADVB: false,
                    hasNWA1000: false,
                    hasNWA1050: false,
                    hasNWA1100: false,
                    hasNSW200: false,
                    hasNSW250: false,
                    hasNSW1000: false,
                    hasNSE1000: false
                });
            }
            
            const locationData = locationMap.get(location);
            
            if (productCode === 'NASVC-ESS-A') {
                locationData.essentialModelA += quantity;
                locationData.productNameESSA = productName;
                locationData.hasEssentialModelA = true;
            }else if (productCode === 'NASVC-ESS-B') {
                locationData.essentialModelB += quantity;
                locationData.productNameESSB = productName;
                locationData.hasEssentialModelB = true;
            }else if (productCode === 'NASVC-ESS-C') {
                locationData.essentialModelC += quantity;
                locationData.productNameESSC = productName;
                locationData.hasEssentialModelC = true;
            }else if (productCode === 'NASVC-ADV-B') {
                locationData.ADVModelB += quantity;
                locationData.productNameADVB = productName;
                locationData.hasADVB = true;
            }else if (productCode === 'NASVC-ADV-C') {
                locationData.ADVModelC += quantity;
                locationData.productNameADVC = productName;
                locationData.hasADVC = true;
            } else if (productCode === 'NWA1000') {
                locationData.nwa1000 += quantity;
                locationData.productNameNWA1000 = productName;
                locationData.hasNWA1000 = true;
            } else if (productCode === 'NWA1050') {
                locationData.nwa1050 += quantity;
                locationData.productNameNWA1050 = productName;
                locationData.hasNWA1050 = true;
            } else if (productCode === 'NWA1100') {
                locationData.nwa1100 += quantity;
                locationData.productNameNWA1100 = productName;
                locationData.hasNWA1100 = true;
            } else if (productCode === 'NSW200') {
                locationData.nsw200 += quantity;
                locationData.productNameNSW200 = productName;
                locationData.hasNSW200 = true;
            } else if (productCode === 'NSW250') {
                locationData.nsw250 += quantity;
                locationData.productNameNSW250 = productName;
                locationData.hasNSW250 = true;
            } else if (productCode === 'NSW1000') {
                locationData.nsw1000 += quantity;
                locationData.productNameNSW1000 = productName;
                locationData.hasNSW1000 = true;
            } else if (productCode === 'NSE1000') {
                locationData.nse1000 += quantity;
                locationData.productNameNSe1000 = productName;
                locationData.hasNSE1000 = true;
            }
            
            locationData.availableWiredPorts = this.calculateAvailableWiredPorts(locationData);
        });
        
        this.locationSummaries = Array.from(locationMap.values());
    }
    
    // Calculate available wired ports
    calculateAvailableWiredPorts(locationData) {
        const totalPorts = (
            (locationData.nsw250 * 16) + 
            (locationData.nsw200 * 48) + 
            (locationData.nsw1000 * 48)
        );
        
        const usedPorts = (
            locationData.nwa1000 + 
            locationData.nwa1050 + 
            locationData.nwa1100
        );
        console.log('usedPorts== ' + usedPorts);
        return totalPorts - usedPorts;
    }
}