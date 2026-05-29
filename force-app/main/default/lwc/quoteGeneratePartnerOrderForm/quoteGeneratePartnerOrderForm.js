import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import getFieldSetFields from '@salesforce/apex/QuoteGeneratePartnerOrderFormCtrl.getFieldSetFields';
import saveUpdatedFields from '@salesforce/apex/QuoteGeneratePartnerOrderFormCtrl.saveUpdatedFields';
import getPicklistValues from '@salesforce/apex/QuoteGeneratePartnerOrderFormCtrl.getPicklistValues';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import getFieldsApiName from '@salesforce/apex/QuoteGeneratePartnerOrderFormCtrl.retriveFieldsApiName';
import getNewCreatedRecord from '@salesforce/apex/QuoteGeneratePartnerOrderFormCtrl.retrieveNewCreatedRecord';
import docuSignPartnerOrderFormLabel from '@salesforce/label/c.DocuSign_Partner_Order_Form_Field_Set_Name';
import validateLocationQuoteLines from '@salesforce/apex/QuoteGeneratePartnerOrderFormCtrl.validateQuoteLines';

export default class QuoteGeneratePartnerOrderForm extends NavigationMixin(LightningElement) {
    @api recordId;
    @api fieldSetName;
    @track fields = [];
    @track error;
    wireRecordId;
    loading;
    createRecord = false;
    @track newRecApiName;
    @track newRecordFieldApiName;
    @track newCreatedlookupRecord;
    @track newRecLabel;
    @track newRecordFields = [];
    docuSignPartnerOrderForm_Label = docuSignPartnerOrderFormLabel;
    @track showErrorMessage = false;
    @track errorMessage = '';
    @track createNewContact = false;


    connectedCallback() {
        this.recordId = this.wireRecordId;
        const style = document.createElement('style');
        style.innerHTML = `
                .slds-modal__container {
                    max-width: 90% !important;
                    width: 90% !important;
                }
            `;
        document.head.appendChild(style);
        if (this.recordId) {
            this.loading = true;
            //  this.fetchFields();
            this.checkLocationQuoteLines();
        }

    }

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        //    alert('1');
        if (currentPageReference) {
            //it gets executed before the connected callback and avilable to use
            this.wireRecordId = currentPageReference.state.recordId;
        }
    }

    fetchFields() {

        //    alert('2');
        getFieldSetFields({ fieldSetName: this.docuSignPartnerOrderForm_Label, recordId: this.recordId })
            .then(result => {
                console.log(JSON.stringify(result));
                // Process fields and fetch picklist options
                const fieldsWithFlags = result
                    .filter(field => {

                        if (field.type === 'BOOLEAN' && field.value === 'false') {
                            field.value = null;
                        }

                        // For other field types, return true if value is falsy (null, undefined, empty string, etc.)
                        return !field.value;
                    }) // Only include fields with blank values
                    .map(field => ({
                        ...field,
                        isTextField: field.type === 'STRING' || field.type === 'TEXTAREA',
                        isPicklistField: field.type === 'PICKLIST',
                        isLookupField: field.type === 'REFERENCE',
                        isNumberField: field.type === 'DOUBLE',
                        isCheckboxField: field.type === 'BOOLEAN',
                        isRequired: true,
                        iconName: this.getIconNameForObject(field.referenceObjectName),
                        picklistOptions: [], // Placeholder for picklist options
                        lookupOptions: []
                    }));

                // Fetch picklist options for picklist fields
                const picklistPromises = fieldsWithFlags
                    .filter(field => field.isPicklistField)
                    .map(field =>
                        getPicklistValues({ objectName: 'SBQQ__Quote__c', fieldName: field.apiName })
                            .then(options => {
                                field.picklistOptions = options;
                            })
                            .catch(error => {
                                console.error('Picklist error:', error);
                            })
                    );

                Promise.all(picklistPromises).then(() => {
                    this.fields = fieldsWithFlags;
                    console.log('this.fields===' + JSON.stringify(this.fields));
                    this.recordExist = fieldsWithFlags.length > 0;
                    this.error = null;

                    if (!this.recordExist) {
                        this.loading = true;
                        const fieldValues = new Map();
                        saveUpdatedFields({
                            quoteId: this.recordId, fieldValues
                        })
                            .then(() => {
                                this.error = null;
                                this.loading = false;
                                const vfPageUrl = '/apex/QuotePartnerDocGenerator?Id=' + this.recordId;
                                this[NavigationMixin.Navigate]({
                                    type: 'standard__webPage',
                                    attributes: {
                                        url: vfPageUrl
                                    }
                                });
                                this.loading = false;
                                this.handleClose();
                            })
                            .catch(error => {
                                this.loading = false;
                                console.log(JSON.stringify(error));
                                this.error = error;
                            });
                        //     const vfPageUrl = '/apex/QuotePartnerDocGenerator?Id=' + this.recordId;
                        //     this[NavigationMixin.Navigate]({
                        //         type: 'standard__webPage',
                        //         attributes: {
                        //             url: vfPageUrl
                        //         }
                        // });
                        console.log('this.recordExist::' + JSON.stringify(this.recordExist));
                    }
                    this.loading = false;
                    // if (!this.recordExist) {
                    //     // Wait for validation before redirecting
                    //     validateQuoteLines({ quoteId: this.recordId })
                    //         .then(result => {
                    //             if (result.status && result.status === 'Success') {
                    //                 // Only redirect if validation passes
                    //                 const vfPageUrl = '/apex/QuotePartnerDocGenerator?Id=' + this.recordId;
                    //                 this[NavigationMixin.Navigate]({
                    //                     type: 'standard__webPage',
                    //                     attributes: {
                    //                         url: vfPageUrl
                    //                     }
                    //                 });
                    //             }
                    //         });
                    // }
                });



            })
            .catch(error => {
                this.error = error.body.message;
                this.loading = false;
                this.fields = [];
            });

    }


    handleInputChange(event) {
        const { name, checked, type } = event.target;

        // Determine value based on input type
        const value = type === 'checkbox' ? checked : event.target.value;

        // Update Section 1
        this.fields = this.fields.map((field) => {
            if (field.apiName === name) {
                return {
                    ...field,
                    value,  // Use the determined value
                    isRequired: type === 'checkbox' ? !checked : !value
                };
            }
            return field;
        });
    }

    handleLookupSelection(event) {
        //const selectedValue = event.detail.selectedRecord.Id;
        const fieldName = event.target.dataset.id;

        if (event.detail.selectedRecord != undefined) {
            //if clicked on New Record Create
            if (event.detail.selectedRecord === true) {
                this.loading = true;
                this.fields.forEach(field => {
                    if (field.apiName === fieldName) {
                        if (field.referenceObjectName === 'Contact') {
                            this.createNewContact = true;
                            this.loading = false;
                            this.newRecApiName = field.referenceObjectName;
                            this.newRecordFieldApiName = field.apiName;
                        } else {
                            this.getLookupObjectFields(field.referenceObjectName);
                            this.newRecApiName = field.referenceObjectName;
                            this.newRecordFieldApiName = field.apiName;
                            this.newRecLabel = field.refObjectLabel;
                        }

                    }
                });
                return;
            }
            // if record selected           
            let value = event.detail.selectedRecord.Id;
            this.fields = this.fields.map((field) => {
                if (field.apiName === fieldName) {
                    return { ...field, value, isRequired: !value, completefield: false }; // Update value and isRequired
                }
                return field;
            });
        } else {
            let value = undefined;
            this.fields = this.fields.map((field) => {
                if (field.apiName === fieldName) {

                    return { ...field, value, isRequired: !value, completefield: true }; // Update value and isRequired
                }
                return field;
            });
        }

    }


    handleClose() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    handleSave() {
        this.loading = true;
        if (!this.recordExist) {
            //   alert('this.recordExist==='+this.recordExist);
            const vfPageUrl = '/apex/QuotePartnerDocGenerator?Id=' + this.recordId;
            this[NavigationMixin.Navigate]({
                type: 'standard__webPage',
                attributes: {
                    url: vfPageUrl
                }
            });
            return;
        }

        const allFieldsValid = this.validateFields();

        if (!allFieldsValid) {
            this.loading = false;
            return;
        }

        const fieldValues = this.fields
            .reduce((quote, field) => {
                quote[field.apiName] = field.value;
                return quote;
            }, {});
        saveUpdatedFields({
            quoteId: this.recordId, fieldValues
        })
            .then(() => {
                this.error = null;
                this.loading = false;
                const vfPageUrl = '/apex/QuotePartnerDocGenerator?Id=' + this.recordId;
                this[NavigationMixin.Navigate]({
                    type: 'standard__webPage',
                    attributes: {
                        url: vfPageUrl
                    }
                });
                this.handleClose();
            })
            .catch(error => {
                this.loading = false;
                console.log(JSON.stringify(error));
                this.error = error;
            });

        let isValid = this.validateFields();

        if (!isValid) {
            this.showErrorMessage = true;
            this.errorMessage = 'Please fill out all required fields before proceeding.';
        } else {
            this.showErrorMessage = false;
            this.errorMessage = '';
            // Proceed with save logic
        }
    }

    getIconNameForObject(objectName) {
        //   alert('6');
        // Map of Salesforce standard object icons
        const objectIcons = {
            'Account': 'standard:account',
            'Contact': 'standard:contact',
            'Opportunity': 'standard:opportunity',
            'Lead': 'standard:lead',
            // Add more mappings as needed
            'default': 'standard:default'
        };

        // Return the icon for the specific object, or default if not found
        return objectIcons[objectName] || objectIcons['default'];
    }


    validateFields() {
        //  this.showErrorMessage = true;
        let isValid = true;
        const requiredFields = this.fields
            .filter(field => field.isRequired);

        requiredFields.forEach(field => {
            let inputElement;
            let isFieldValid = true;

            // Validation for different field types
            if (field.isTextField || field.isNumberField) {
                inputElement = this.template.querySelector(`lightning-input[data-id="${field.apiName}"]`);
                isFieldValid = inputElement && inputElement.value;
            } else if (field.isPicklistField) {
                inputElement = this.template.querySelector(`lightning-combobox[data-id="${field.apiName}"]`);
                isFieldValid = inputElement && inputElement.value;
            } else if (field.isLookupField) {
                // Custom lookup validation
                inputElement = this.template.querySelector(`c-custom-lookup-lwc[data-id="${field.apiName}"]`);
                isFieldValid = field.value; // Check if value is set during lookup selection
            }

            // Check field validity
            if (!isFieldValid) {
                isValid = false;

                // Trigger validation display
                if (inputElement) {
                    if (inputElement.reportValidity) {
                        inputElement.reportValidity();
                    } else {
                        field.completefield = true;
                        // For custom lookup, you might need a custom method
                        const lookupContainer = inputElement.closest('.lookup-container');
                        if (lookupContainer) {
                            lookupContainer.classList.add('slds-has-error');
                        }
                    }
                }
            }
        });

        // If not all fields are valid, show a toast
        if (!isValid) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Please fill out all required fields.',
                    variant: 'error',
                })
            );
        }

        return isValid;


    }

    handleCreateRecordCancelClick() {
        this.newRecordFields = [];
        this.createRecord = false;
        this.newRecApiName = '';
        this.newRecordFieldApiName = '';
    }

    handleSuccess(event) {
        getNewCreatedRecord({ objectName: this.newRecApiName, recordId: event.detail.id })
            .then((record) => {
                console.log('Record Data:', record);

                // Access Name if it's part of the fetched fields
                if (record) {
                    let value = event.detail.id;
                    this.fields = this.fields.map((field) => {
                        if (field.apiName === this.newRecordFieldApiName) {
                            this.newCreatedlookupRecord = JSON.parse(JSON.stringify({ "Id": value, "Name": record.Name, "iconName": field.iconName, "sobjectType": field.referenceObjectName, "fieldApiName": field.apiName }));
                            return { ...field, value, isRequired: !value, completefield: false }; // Update value and isRequired
                        }
                        return field;
                    });
                } else {
                    console.log('Name field is not part of the provided fields.');
                }
            })
            .catch((error) => {
                console.error('Error fetching record details:', error);
            });

        this.newRecordFields = [];
        this.createRecord = false;
        this.loading = false;
    }

    getLookupObjectFields(objectApiName) {
        console.log('getFieldsApiName==' + objectApiName);

        getFieldsApiName({ objectName: objectApiName }) // Replace 'Contact' with your lookup object
            .then(results => {
                if (results) {
                    this.newRecordFields = results;
                    this.createRecord = true;
                }
                this.loading = false;
            })
            .catch(error => {
                console.log(JSON.stringify(error));
                this.loading = false;
            });
    }

    handleSubmitNewRecord() {
        this.loading = true;
    }


    checkLocationQuoteLines() {
        validateLocationQuoteLines({ quoteId: this.recordId })
            .then(result => {
                // Check if result contains 'status' key (successful validation)
                if (result.status && result.status === 'Success') {
                    this.fetchFields();
                    this.loading = false;
                    this.showErrorMessage = false;
                    this.errorMessage = '';
                    this.errorAccounts = [];
                } else {
                    this.showErrorMessage = true;
                    this.loading = false;
                    // Construct errorAccounts array to pass accountId and accountName to the template
                    // this.errorAccounts = Object.entries(result).map(([accountId, accountName]) => ({
                    //     accountId: accountId,
                    //     accountName: accountName
                    // }));
                    this.errorAccounts = Object.entries(result).map(([accountId, accountName], index, array) => ({
                        accountId,
                        accountName,
                        // accountUrl: `/${accountId}`, // Precomputed URL
                        accountUrl: `/lightning/r/Account/${accountId}/related/Locations__r/view`,
                        showComma: index < array.length - 1 // Precomputed condition for comma
                    }));


                    this.errorMessage = 'There is missing details on the Location object: ';
                }
            })
            .catch(error => {
                this.showErrorMessage = true;
                this.errorMessage = 'An error occurred: ' + error.body.message;
                this.errorAccounts = [];
            });
    }

    handleCloseChildModal() {
        this.createNewContact = false;
    }

    handleContactsaveclick(event) {
        if (event.detail.selectedRecord != undefined) {
            var recordName = event.detail.selectedRecord.FirstName + ' ' + event.detail.selectedRecord.LastName;
            var value = event.detail.selectedRecord.Id;
            this.fields = this.fields.map((field) => {
                if (field.apiName === this.newRecordFieldApiName) {
                    this.newCreatedlookupRecord = JSON.parse(JSON.stringify({ "Id": value, "Name": recordName, "iconName": field.iconName, "sobjectType": field.referenceObjectName, "fieldApiName": field.apiName }));
                    return { ...field, value, isRequired: !value, completefield: false }; // Update value and isRequired
                }
                return field;
            });
            this.createNewContact = false;
        }
    }

}