import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import getFieldSetFields from '@salesforce/apex/QuoteSubmitforApprovalCtrl.getFieldSetFields';
import getFieldSetFieldsTech from '@salesforce/apex/QuoteUtil.fetchFieldsfromFieldSet';
import updateQuoteFieldsTech from '@salesforce/apex/QuoteUtil.saveUpdatedFields';
import updateQuoteFields from '@salesforce/apex/QuoteSubmitforApprovalCtrl.updateQuoteFields';
import getPicklistValues from '@salesforce/apex/QuoteSubmitforApprovalCtrl.getPicklistValues';
import getFieldsApiName from '@salesforce/apex/QuoteSubmitforApprovalCtrl.retriveFieldsApiName';
import getNewCreatedRecord from '@salesforce/apex/QuoteSubmitforApprovalCtrl.retrieveNewCreatedRecord';
import getQuoteApex from '@salesforce/apex/QuoteSubmitforApprovalCtrl.isRequiresApproval';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import getQuoteRec from '@salesforce/apex/QuoteSubmitforApprovalCtrl.getQuoteRecord';
import submit from '@salesforce/apex/QuoteSubmitforApprovalCtrl.onSubmit';
import submitForApprovalLabel from '@salesforce/label/c.Submit_for_Approval_Field_Set_Name';
import { CloseActionScreenEvent } from 'lightning/actions';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import Id from '@salesforce/user/Id';
import USER_PROFILE_NAME_FIELD from '@salesforce/schema/User.Profile.Name';
import getContactInfo from '@salesforce/apex/ContactUpdateController.getContactInfo';
import contactFieldSetName from '@salesforce/label/c.Contact_FieldSet_For_Popup';

export default class QuoteSubmitforApproval extends NavigationMixin(LightningElement) {
    @api recordId;
    @api fieldSetName;
    @track fields = [];
    @track error;
    wireRecordId;
    createRecord = false;
    @track newRecApiName;
    @track newRecordFieldApiName;
    @track newCreatedlookupRecord;
    @track newRecordFields = [];
    @track showErrorMessage = false;
    @track errorMessage = '';
    @track accId;
    @track createNewContact = false;
    recordExist;
    loading = false;
    @track QuoteRecord = [];
    inApproval = false;
    NotSubmitted = false;
    otherApprovalStatus = false;
    hideSubmit = false;
    submitforApproval = submitForApprovalLabel;
    @track contactfields = contactFieldSetName;
    oppApprovalMessage;
    oppStageRequiredMessage;
    oppId;
    oppName;
    userId = Id;
    isSystemAdmin = false;
    @track approvalNeeded = false;
    @track showMissingContactModal = false;
    @track missingContactInfo = {
        Id: '',
        Name: '',
        Email: '',
        Phone: '',
        fieldApiName: '',
        iconName: ''
    };

    @track showTechnicalApprovalScreen = true;
    @track showApprovalScreen = false;


    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            console.log('currentPageReference ', currentPageReference);
            //it gets executed before the connected callback and avilable to use
            this.wireRecordId = currentPageReference.state.recordId;
        }
    }

    @wire(getRecord, { recordId: '$userId', fields: [USER_PROFILE_NAME_FIELD] })
    userDetails({ error, data }) {
        if (data) {
            const profileName = getFieldValue(data, USER_PROFILE_NAME_FIELD);
            this.isSystemAdmin = profileName === 'System Administrator';
        }
        if (error) {
            console.error('Error fetching user profile:', error);
        }
    }

    async connectedCallback() {
        // available in connected callback
        // Add a style tag to the document
        const style = document.createElement('style');
        style.innerHTML = `
            .slds-modal__container {
                max-width: 90% !important;
                width: 1200px !important;
            }
        `;
        document.head.appendChild(style);
        this.loading = true;
        this.recordId = this.wireRecordId;
        if (this.recordId) {
            await this.getOpportunityType();
            await this.getQuote();

        }
    }

    handleCreateRecordCancelClick() {
        this.newRecordFields = [];
        this.createRecord = false;
        this.newRecApiName = '';
        this.newRecordFieldApiName = '';
    }

    async getOpportunityType() {
        try {
            const result = await getQuoteApex({ quoteId: this.recordId });
            this.approvalNeeded = result;
        } catch (error) {
            console.error('Error in getQuote', error);
        }
    }

    async getQuote() {
        await getQuoteRec({ recordId: this.recordId })
            .then((result) => {
                console.log(JSON.stringify(result));
                console.log(this.isSystemAdmin);
                if (result != null && result.SBQQ__Opportunity2__r.StageName !== 'Proposing' && result.SBQQ__Opportunity2__r.StageName !== 'Finalizing' && this.approvalNeeded) {
                    this.oppStageRequiredMessage = true;
                    this.oppId = result.SBQQ__Opportunity2__c;
                    this.oppName = result.SBQQ__Opportunity2__r.Name;
                    this.loading = false;
                    this.hideSubmit = true;
                } else {
                    this.oppApprovalMessage = false;
                    this.oppStageRequiredMessage = false;
                    this.accId = result.SBQQ__Account__c;
                    if (result.ApprovalStatus__c === '' || result.ApprovalStatus__c === undefined || result.ApprovalStatus__c === 'Recalled') {

                    } else if (result.ApprovalStatus__c === 'Pending') {
                        this.inApproval = true;
                        this.hideSubmit = true;
                    } else {
                        this.otherApprovalStatus = true;
                        this.hideSubmit = true;
                    }
                    this.QuoteRecord = result;
                    this.fetchFieldsTech();
                }
            })
            .catch((error) => {
                this.error = error.body.message;
                this.QuoteRecord = [];
                this.loading = false;
            });
    }

    navigateToQuote() {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.recordId,
                objectApiName: 'SBQQ__Quote__c',
                actionName: 'view'
            }
        });
    }

    navigateToOpportunity() {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.oppId,
                objectApiName: 'Opportunity',
                actionName: 'view'
            }
        });
    }

    // evaluateReasonFields() {
    //     const billingFrequency =
    //         this.fields.find(f => f.apiName === 'SBQQ__BillingFrequency__c')?.value;

    //     const paymentTerm =
    //         this.fields.find(f => f.apiName === 'SBQQ__PaymentTerms__c')?.value;

    //     const renewalTerm =
    //         this.fields.find(f => f.apiName === 'SBQQ__RenewalTerm__c')?.value;

    //     const subscriptionTerm =
    //         this.fields.find(f => f.apiName === 'SBQQ__SubscriptionTerm__c')?.value;

    //     this.fields = this.fields.map(field => {
    //         if (field.apiName === 'Billing_Frequency_Reason__c') {
    //             const show = billingFrequency && billingFrequency !== 'Annually';
    //             return { ...field, isVisible: show, isRequired: show };
    //         }

    //         if (field.apiName === 'Payment_Term_Reason__c') {
    //             const show = paymentTerm && paymentTerm !== 'Net 30';
    //             return { ...field, isVisible: show, isRequired: show };
    //         }

    //         if (field.apiName === 'Renewal_Term_Reason__c') {
    //             const show = renewalTerm && renewalTerm !== '12';
    //             return { ...field, isVisible: show, isRequired: show };
    //         }

    //         if (field.apiName === 'Subscription_Term_Reason_Non_Standard__c') {
    //             const show = subscriptionTerm && subscriptionTerm !== '60' && subscriptionTerm !== '48' && subscriptionTerm !== '36';
    //             return { ...field, isVisible: show, isRequired: show };
    //         }

    //         return field;
    //     });
    //     console.log(JSON.stringify(this.fields) + 'after evaluate');
    // }

    loadFields() {
        getFieldSetFields({ fieldSetName: submitForApprovalLabel, recordId: this.recordId })
            .then((result) => {
                console.log(JSON.stringify(result));
                const billingFrequency =
                    result.find(f => f.apiName === 'SBQQ__BillingFrequency__c')?.value;

                const paymentTerm =
                    result.find(f => f.apiName === 'SBQQ__PaymentTerms__c')?.value;

                const renewalTerm =
                    result.find(f => f.apiName === 'SBQQ__RenewalTerm__c')?.value;

                const subscriptionTerm =
                    result.find(f => f.apiName === 'SBQQ__SubscriptionTerm__c')?.value;

                const fieldsWithFlags = result
                    .filter(field => {

                        if (field.type === 'BOOLEAN' && field.value === 'false') {
                            field.value = null;
                        }

                        return !field.value;
                    }) // Only include fields with blank values
                    // .map(field => ({
                    //     ...field,
                    //     hasLookupFilter: field.apiName === 'Signer__c' || field.apiName === 'SBQQ__PrimaryContact__c' || field.apiName === 'Main_Contact__c',
                    //     isTextField: field.type === 'STRING',
                    //     isTextareaField: field.type === 'TEXTAREA',
                    //     isPicklistField: field.type === 'PICKLIST',
                    //     isLookupField: field.type === 'REFERENCE',
                    //     isNumberField: field.type === 'DOUBLE',
                    //     isCheckboxField: field.type === 'BOOLEAN',
                    //     isRequired: true,
                    //     //isVisible: !DRIVER_FIELDS.includes(field.apiName),
                    //     iconName: this.getIconNameForObject(field.referenceObjectName),
                    //     picklistOptions: [], // Placeholder for picklist options
                    //     lookupOptions: []
                    // }));

                    .map(field => {
                        let isVisible = true;
                        let isRequired = true;

                        // ===== Reason Field Logic (moved from evaluateReasonFields) =====
                        if (field.apiName === 'Billing_Frequency_Reason__c') {
                            isVisible = billingFrequency && billingFrequency !== 'Annually' && billingFrequency !== 'Upfront';
                                isRequired = isVisible;
                        }

                        if (field.apiName === 'Payment_Term_Reason__c') {
                            isVisible = paymentTerm && paymentTerm !== 'Net 30';
                            isRequired = isVisible;
                        }

                        if (field.apiName === 'Renewal_Term_Reason__c') {
                            isVisible = renewalTerm && renewalTerm !== '12';
                            isRequired = isVisible;
                        }

                        if (field.apiName === 'Subscription_Term_Reason_Non_Standard__c') {
                            isVisible =
                                subscriptionTerm &&
                                !['60', '48', '36'].includes(subscriptionTerm);
                            isRequired = isVisible;
                        }

                        return {
                            ...field,
                            hasLookupFilter:
                                field.apiName === 'Signer__c' ||
                                field.apiName === 'SBQQ__PrimaryContact__c' ||
                                field.apiName === 'Main_Contact__c',

                            isTextField: field.type === 'STRING',
                            isTextareaField: field.type === 'TEXTAREA',
                            isPicklistField: field.type === 'PICKLIST',
                            isLookupField: field.type === 'REFERENCE',
                            isNumberField: field.type === 'DOUBLE',
                            isCheckboxField: field.type === 'BOOLEAN',

                            isVisible,
                            isRequired,
                            iconName: this.getIconNameForObject(field.referenceObjectName),
                            picklistOptions: [],
                            lookupOptions: []
                        };
                    });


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
                    //this.evaluateReasonFields();
                    console.log(this.fields + '=========this.fields===========');
                    this.recordExist = fieldsWithFlags.length > 0;
                    const visibleFields = this.fields.filter(f => f.isVisible) > 0;
                    console.log(visibleFields + '----t-----visibleFields');
                    if (!visibleFields) {
                        this.NotSubmitted = true;
                    }else{
                        this.NotSubmitted = false;
                    }
                    console.log(this.NotSubmitted + '--------------00000');
                    console.log(fieldsWithFlags.length + '--------------fieldsWithFlags.length');
                    console.log(this.recordExist + '--------------this.recordExist');
                    console.log(JSON.stringify(fieldsWithFlags) + '--------------this.fieldsWithFlags');
                    this.error = null;

                    this.loading = false;
                });
            })
            .catch((error) => {
                this.error = error.body;
                this.fields = [];
                this.loading = false;
            });
    }


    handleInputChange(event) {

        const { name, checked, type } = event.target;

        // Determine value based on input type
        const value = type === 'checkbox' ? checked : event.target.value;



        if (this.showTechnicalApprovalScreen) {
            // Update Technical
            this.fieldsTech = this.fieldsTech.map((field) => {
                if (field.apiName === name) {
                    return {
                        ...field,
                        value,  // Use the determined value
                        isRequired: type === 'checkbox' ? !checked : !value
                    };
                }
                return field;
            });
        } else {
            // Update Contact fields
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
        console.log('fieldsTech  ====' + JSON.stringify(this.fieldsTech));
        console.log('contact fields ====' + JSON.stringify(this.fields));
        //this.evaluateReasonFields();
    }

    handleLookupSelection(event) {
        const fieldName = event.target.dataset.id;
        console.log('Selected Record:', JSON.stringify(event.detail.selectedRecord));

        if (event.detail.selectedRecord != undefined) {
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
                        }
                    }
                });
                return;
            }

            const selectedRecord = event.detail.selectedRecord;
            const value = selectedRecord.Id;

            // Use the field metadata instead of relying on sobjectType from the record
            const field = this.fields.find(f => f.apiName === fieldName);
            if (field && field.referenceObjectName === 'Contact') {
                getContactInfo({ contactId: value })
                    .then(({ contact, fieldNames }) => {
                        console.log('Fetched contact:', contact);
                        console.log('Field names:', fieldNames);

                        // Find missing fields by checking which field names are NOT keys on contact
                        const missingFields = fieldNames.filter(field => {
                            if (field === 'Id') return false; // ignore Id
                            return !(field in contact); // missing if not present in contact object
                        });

                        console.log('Missing fields:', missingFields);

                        if (missingFields.length > 0) {
                            this.missingContactInfo = {
                                Id: contact.Id,
                                Name: contact.Name,
                                missingFields: missingFields,
                                fieldApiName: fieldName,
                                iconName: this.getIconNameForObject('Contact')
                            };
                            this.showMissingContactModal = true;
                        } else {
                            this.fields = this.fields.map(field => {
                                if (field.apiName === fieldName) {
                                    return { ...field, value, isRequired: false, completefield: false };
                                }
                                return field;
                            });
                            this.showMissingContactModal = false;
                        }
                    })
                    .catch(error => {
                        console.error('Failed to fetch contact info:', error);
                    });

                return;
            }

            // For other objects
            this.fields = this.fields.map((field) => {
                if (field.apiName === fieldName) {
                    return { ...field, value, isRequired: !value, completefield: false };
                }
                return field;
            });

        } else {
            // Deselect
            this.fields = this.fields.map((field) => {
                if (field.apiName === fieldName) {
                    return { ...field, value: undefined, isRequired: true, completefield: true };
                }
                return field;
            });
        }
    }


    handleClose() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    SubmitforApproval() {
        submit({ quoteId: this.recordId })
            .then((result) => {
                if (result) {
                    this.handleClose();
                    this.loading = false;
                    window.location.href = '/' + this.recordId;
                }
            })
            .catch((error) => {
                this.error = error.body.message;
                this.loading = false;
            });
    }

    handleSave() {
        this.loading = true;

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
        updateQuoteFields({ quoteId: this.recordId, fieldValues })
            .then(() => {
                this.error = null;
                this.SubmitforApproval();
            })
            .catch((error) => {
                this.error = error.body.message;
                this.loading = false;
            });

    }

    getIconNameForObject(objectName) {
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
        let isValid = true;

        const requiredFields = this.fields.filter(
            field => field.isRequired && field.isVisible
        );

        requiredFields.forEach(field => {
            let inputElement;
            let isFieldValid = true;

            if (field.isTextField || field.isNumberField || field.isTextareaField) {
                inputElement = this.template.querySelector(
                    `lightning-input[data-id="${field.apiName}"],
                 lightning-textarea[data-id="${field.apiName}"]`
                );

                isFieldValid =
                    field.value !== undefined &&
                    field.value !== null &&
                    field.value !== '';
            }
            else if (field.isPicklistField) {
                inputElement = this.template.querySelector(
                    `lightning-combobox[data-id="${field.apiName}"]`
                );

                isFieldValid =
                    field.value !== undefined &&
                    field.value !== null &&
                    field.value !== '';
            }
            else if (field.isLookupField) {
                isFieldValid = !!field.value;
            }

            if (!isFieldValid) {
                isValid = false;

                if (inputElement?.reportValidity) {
                    inputElement.reportValidity();
                } else {
                    field.completefield = true;
                }
            }
        });

        if (!isValid) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Please fill out all required fields.',
                    variant: 'error'
                })
            );
        }

        return isValid;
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
        getFieldsApiName({ objectName: objectApiName })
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
                    return { ...field, value, isRequired: !value, completefield: false };
                }
                return field;
            });
            this.createNewContact = false;
        }
    }

    handleContactSave(event) {
        const updatedContactInfo = event.detail;

        this.fields = this.fields.map(field => {
            if (field.apiName === updatedContactInfo.fieldApiName) {
                this.newCreatedlookupRecord = {
                    Id: updatedContactInfo.Id,
                    Name: updatedContactInfo.Name,
                    iconName: field.iconName,
                    sobjectType: 'Contact',
                    fieldApiName: field.apiName
                };
                return { ...field, value: updatedContactInfo.Id, isRequired: false, completefield: false };
            }
            return field;
        });

        this.showMissingContactModal = false;

        this.missingContactInfo = {
            Id: '',
            Name: '',
            Email: '',
            Phone: '',
            fieldApiName: '',
            iconName: ''
        };
    }

    handleCloseMissingContactModal() {
        this.showMissingContactModal = false;

        const fieldApiName = this.missingContactInfo.fieldApiName;

        const lookup = this.template.querySelector(`c-custom-lookup-lwc[data-id="${fieldApiName}"]`);
        if (lookup) {
            lookup.clearSelection();
        }

        this.missingContactInfo = {
            Id: '',
            Name: '',
            Email: '',
            Phone: '',
            fieldApiName: '',
            iconName: ''
        };
    }

    //Technical code start
    fetchFieldsTech() {
        getFieldSetFieldsTech({ fieldSetName: 'Technical_Approval', recordId: this.recordId })
            .then(result => {
                // Process fields and fetch picklist options
                console.log('===result=======' + JSON.stringify(result));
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
                        isDisabled: field.apiName === 'StageName',
                        hasLookupFilter: field.apiName === 'New_Business_Opportunity__c' || field.apiName === 'Pricebook2Id',
                        isTextField: field.type === 'STRING' || field.type === 'TEXTAREA',
                        isPicklistField: field.type === 'PICKLIST',
                        isLookupField: field.type === 'REFERENCE',
                        isNumberField: field.type === 'DOUBLE',
                        isCheckboxField: field.type === 'BOOLEAN',
                        isDateField: field.type === 'DATE',
                        isMultiPicklistField: field.type === 'MULTIPICKLIST',
                        isRequired: field.required,
                        iconName: this.getIconNameForObject(field.referenceObjectName),
                        picklistOptions: [], // Placeholder for picklist options
                        lookupOptions: []
                    }));

                // Fetch picklist options for picklist fields
                const picklistPromises = fieldsWithFlags
                    .filter(field => field.isPicklistField || field.isMultiPicklistField)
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
                    //console.log('fieldsWithFlags======================'+JSON.stringify(fieldsWithFlags));
                    this.fieldsTech = fieldsWithFlags;
                    this.recordExistTech = fieldsWithFlags.length > 0;
                    console.log(JSON.stringify(fieldsWithFlags) + '+++++++++fieldsWithFlags');
                    console.log('this.approvalNeeded====+++----' + this.approvalNeeded);
                    if (fieldsWithFlags.length == 0 || !this.approvalNeeded) {
                        this.showTechnicalApprovalScreen = false;
                        this.loadFields();
                    }
                    this.errorTech = null;
                    this.loading = false;
                });

            })
            .catch(error => {
                console.log('errorinpromise' + JSON.stringify(error));
                //this.errorTech = error.body.message;
                this.loading = false;
                this.fieldsTech = [];
            });

    }

    handleNext() {
        this.loading = true;
        if (!this.recordExistTech) {
            return;
        }

        const allFieldsValid = this.validateFieldsTech();

        if (!allFieldsValid) {
            this.loading = false;
            return;
        }

        const fieldValues = this.fieldsTech
            .reduce((opp, field) => {
                opp[field.apiName] = field.value;
                return opp;
            }, {});
        console.log('fieldValues====Final' + JSON.stringify(fieldValues));
        updateQuoteFieldsTech({
            quoteId: this.recordId, fieldValues
        })
            .then((result) => {
                if (result != null) {
                    this.errorTech = null;
                    this.loading = false;
                    this.showTechnicalApprovalScreen = false;
                    this.loadFields();
                }
            })
            .catch(error => {
                this.loading = false;
                this.errorTech = error.body.message;
            });
    }

    validateFieldsTech() {
        let isValid = true;
        const requiredFields = this.fieldsTech
            .filter(field => field.isRequired);

        requiredFields.forEach(field => {
            let inputElement;
            let isFieldValid = true;

            // Validation for different field types
            if (field.isTextField || field.isNumberField || field.isDateField) {
                inputElement = this.template.querySelector(`lightning-input[data-id="${field.apiName}"]`);
                isFieldValid = inputElement && inputElement.value;
            } else if (field.isPicklistField) {
                inputElement = this.template.querySelector(`lightning-combobox[data-id="${field.apiName}"]`);
                isFieldValid = inputElement && inputElement.value;
            } else if (field.isMultiPicklistField) {
                inputElement = this.template.querySelector(`lightning-dual-listbox[data-id="${field.apiName}"]`);
                isFieldValid = inputElement && Array.isArray(inputElement.value) && inputElement.value.length > 0;
            } else if (field.isCheckboxField) {
                inputElement = this.template.querySelector(`lightning-input[data-id="${field.apiName}"]`);
                isFieldValid = inputElement && inputElement.checked !== false;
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

}