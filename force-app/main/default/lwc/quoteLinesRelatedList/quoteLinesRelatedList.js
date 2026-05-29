import { LightningElement, api, wire } from 'lwc';
import getQuoteLines from '@salesforce/apex/QuoteLineController.getQuoteLines';
import getUserProfileName from '@salesforce/apex/QuoteLineController.getUserProfileName';

// Constants
const NO_LOCATION = 'No Location';
const LIGHTNING_BASE_URL = '/lightning/r';
const OBJECT_TYPES = {
    QUOTE_LINE: 'SBQQ__QuoteLine__c',
    QUOTE: 'SBQQ__Quote__c',
    ACCOUNT: 'Account',
    LOCATION: 'Locations__c'
};

export default class QuoteLinesRelatedList extends LightningElement {
    @api recordId;
    
    // Private reactive properties
    groupedData = [];
    isModalOpen = false;
    selectedLine = {};
    profileName;
    error;

    /**
     * Wire service to fetch quote lines
     */
    @wire(getQuoteLines, { quoteId: '$recordId' })
    wiredQuoteLines({ error, data }) {
        if (data) {
            this.groupedData = this.groupByLocation(data);
            this.error = undefined;
        } else if (error) {
            this.handleError('Error loading quote lines', error);
            this.groupedData = [];
        }
    }

    /**
     * Wire service to fetch user profile
     */
    @wire(getUserProfileName)
    wiredProfile({ error, data }) {
        if (data) {
            this.profileName = data;
            this.error = undefined;
        } else if (error) {
            this.handleError('Error loading profile', error);
        }
    }

    /**
     * Groups quote lines by location
     * @param {Array} records - Array of quote line records
     * @returns {Array} Grouped data by location
     */
    groupByLocation(records) {
        if (!records?.length) {
            return [];
        }

        const locationMap = new Map();

        records.forEach(record => {
            const locName = record.Locations__r?.Name || NO_LOCATION;
            const locId = record.Locations__c || '';

            if (!locationMap.has(locName)) {
                locationMap.set(locName, {
                    locationId: locId,
                    lines: []
                });
            }

            locationMap.get(locName).lines.push(this.enrichRecordWithUrls(record));
        });

        return this.transformLocationMapToArray(locationMap);
    }

    /**
     * Enriches record with Lightning URLs
     * @param {Object} record - Quote line record
     * @returns {Object} Record with added URL properties
     */
    enrichRecordWithUrls(record) {
        return {
            ...record,
            recordUrl: this.buildRecordUrl(OBJECT_TYPES.QUOTE_LINE, record.Id),
            quoteUrl: this.buildRecordUrl(OBJECT_TYPES.QUOTE, record.SBQQ__Quote__c),
            accountUrl: this.buildRecordUrl(OBJECT_TYPES.ACCOUNT, record.SBQQ__Quote__r?.SBQQ__Account__c),
            locationUrl: this.buildRecordUrl(OBJECT_TYPES.LOCATION, record.Locations__c)
        };
    }

    /**
     * Builds Lightning record URL
     * @param {String} objectType - Salesforce object API name
     * @param {String} recordId - Record ID
     * @returns {String} Full Lightning URL or '#'
     */
    buildRecordUrl(objectType, recordId) {
        return recordId ? `${LIGHTNING_BASE_URL}/${objectType}/${recordId}/view` : '#';
    }

    /**
     * Transforms location map to array format
     * @param {Map} locationMap - Map of locations and their lines
     * @returns {Array} Array of grouped location data
     */
    transformLocationMapToArray(locationMap) {
        return Array.from(locationMap.entries()).map(([location, group]) => ({
            location,
            locationUrl: this.buildRecordUrl(OBJECT_TYPES.LOCATION, group.locationId),
            count: group.lines.length,
            rows: group.lines
        }));
    }

    /**
     * Handles product click to open modal
     * @param {Event} event - Click event
     */
    handleProductClick(event) {
        const lineId = event.currentTarget.dataset.id;
        
        if (!lineId) {
            return;
        }

        const foundLine = this.findLineById(lineId);
        
        if (foundLine) {
            this.selectedLine = foundLine;
            this.isModalOpen = true;
        }
    }

    /**
     * Finds quote line by ID across all groups
     * @param {String} lineId - Quote line ID to find
     * @returns {Object|null} Found line or null
     */
    findLineById(lineId) {
        for (const group of this.groupedData) {
            const found = group.rows.find(line => line.Id === lineId);
            if (found) {
                return found;
            }
        }
        return null;
    }

    /**
     * Closes the modal and resets selected line
     */
    closeModal() {
        this.isModalOpen = false;
        this.selectedLine = {};
    }

    /**
     * Handles errors consistently
     * @param {String} message - Error message
     * @param {Object} error - Error object
     */
    handleError(message, error) {
        this.error = error;
        console.error(message, error);
        // You can add toast notification here if needed
        // this.dispatchEvent(new ShowToastEvent({...}));
    }

    /**
     * Getter to check if data exists
     */
    get hasData() {
        return this.groupedData?.length > 0;
    }
}