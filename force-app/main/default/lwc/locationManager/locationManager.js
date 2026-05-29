import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import validateDuplicateLocation from '@salesforce/apex/LocationCreateandUpdateController.validateDuplicateLocation';
import validateLocationEdit from '@salesforce/apex/LocationCreateandUpdateController.validateLocationEdit';
import saveLocationRecord from '@salesforce/apex/LocationCreateandUpdateController.saveLocationRecord';
import retriveLocationRecord from '@salesforce/apex/LocationCreateandUpdateController.getLocationRecord';
import getCountries from '@salesforce/apex/LocationCreateandUpdateController.getPicklistValues';
import retriveAccountRecord from '@salesforce/apex/LocationCreateandUpdateController.getAccountRecord';
import isAddressReadOnly from '@salesforce/apex/LocationCreateandUpdateController.isAddressReadOnly';
import getMultipleFieldMetadata from '@salesforce/apex/LocationCreateandUpdateController.getMultipleFieldHelpTexts';
import stateListCustomMetadata from '@salesforce/apex/LocationCreateandUpdateController.retriveUnitedStatesStateList';

export default class LocationManager extends NavigationMixin(LightningElement) {
    @api recordId; // For edit mode
    @api mode; // 'create' or 'edit'
    @api accountId; // Pre-populate account in create mode
    @track accountName = '';
    @track locationData = {
        Name: '',
        Account__c: '',
        Building_Type__c: '',
        Number_of_Closets_per_floor__c: '',
        Sq_ft_per_Floor__c: '',
        Wired_ports_per_floor__c: '',
        Number_of_Floors__c: '',
        addressCountry: '',
        addressStreet: '',
        addressCity: '',
        addressState: '',
        addressZip: '',
        Country__c: '',
        Floor__c: '',
        Additional_information__c: '',
        Number_of_Users_per_Floor__c: ''
    };

    @track validationErrors = {};
    @track isLoading = false;
    @track isAddressLocked = false;
    @track addressSearchResults = [];
    @track showAddressSearch = false;
    @track searchTerm = '';
    @track buildingTypeOptions;
    @track accountLink;
    @track countryOption = [];
    @track floorHelpText = '';
    @track fieldMetadata = {};
    @track accountHelpText = '';
    isVisibleAddressFields = false;
    isAccountSelVisible = false;
    @track usStateValuesList = [];

    get options() {
        return [
            { label: 'New', value: 'new' },
            { label: 'In Progress', value: 'inProgress' },
            { label: 'Finished', value: 'finished' },
        ];
    }

    get getStateOptions() {
        return [
        { label: '--None--', value: '' },
        ];
    }

    // Add these getter methods to your JavaScript class
    get locationNameClass() {
        return this.validationErrors.locationName ? 'slds-input slds-has-error' : 'slds-input';
    }

    get buildingTypeClass() {
        return this.validationErrors.buildingType ? 'slds-select slds-has-error' : 'slds-select';
    }

    get sqFtPerFloorClass() {
        return this.validationErrors.sqFtPerFloor ? 'slds-input slds-has-error' : 'slds-input';
    }

    get numberOfFloorsClass() {
        return this.validationErrors.numberOfFloors ? 'slds-input slds-has-error' : 'slds-input';
    }

    get numberOfCoatsClass() {
        return this.validationErrors.numberOfCoats ? 'slds-input slds-has-error' : 'slds-input';
    }

    get addressClass() {
        return this.validationErrors.address ? 'slds-input slds-has-error' : 'slds-input';
    }

    // Getters for template
    get isCreateMode() {
        return this.mode === 'create';
    }

    get isEditMode() {
        return this.mode === 'edit';
    }

    get hasValidationErrors() {
        return Object.keys(this.validationErrors).length > 0;
    }

    get duplicateErrorMessage() {
        return this.validationErrors.floorNumbers?.message || '';
    }

    get editRestrictionMessage() {
        return this.validationErrors.editRestriction?.message || '';
    }

    get modalTitle() {
        return this.mode === 'edit' ? 'Edit Location' : 'New Location';
    }

    isAddressFieldsReadOnly = false;

    
    @wire(getMultipleFieldMetadata, { 
        objectApiName: 'Locations__c', 
        fieldApiNames: ['Floor__c', 'Name', 'Building_Type__c', 'Number_of_Floors__c', 'Account__c'] 
    })
    wiredFieldMetadata({ error, data }) {
        if (data) {
            if (data && data.Floor__c) {
                this.floorHelpText = data.Floor__c;
                this.accountHelpText = data.Account__c;
                this.fieldMetadata = data;
            }
            console.log('Field Metadata:', data);
        }
        if (error) {
            console.error('Error fetching field metadata:', error);
        }
    }

    loadAccountRecord() {
        retriveAccountRecord({ accId: this.accountId })
            .then(result => {
                //alert(JSON.stringify(result));
                if (result != null) {
                    this.accountName = result.Name;
                    this.accountLink = '/' + this.accountId;
                    console.log('Account data:', result);
                }

            })
            .catch(error => {
                console.error('Error loading location record', error);
                this.showToast('Error', 'Failed to load location record', 'error');
            });
    }

    loadLocationRecord() {
        retriveLocationRecord({ locationId: this.recordId })
            .then(result => {
                //this.locationData = result;
                console.log('Location data:', result);
                if (this.mode === 'edit') {
                    this.populateLocationData(result);
                    this.accountName = result.Account__r.Name;
                    this.isAddressFieldsReadOnly = this.locationData?.addressCountry === 'US';
                    this.loadCustomMetadataRecord();
                }
            })
            .catch(error => {
                console.error('Error loading location record', error);
                this.showToast('Error', 'Failed to load location record', 'error');
            });
    }

    loadCustomMetadataRecord() {
        isAddressReadOnly()
            .then(result => {
                if (result !== undefined) {
                    this.isAddressFieldsReadOnly = result;
                }
            })
            .catch(error => {
                console.error('Error fetching metadata', error);
            });
    }

    loadStateListCustomMetadataRecords() {
        stateListCustomMetadata()
            .then(result => {
                if (result !== undefined) {
                    console.log(JSON.stringify(result));
                    this.usStateValuesList = result;
                }
            })
            .catch(error => {
                console.error('Error fetching metadata', error);
            });
    }

    loadCountryOptions() {
        getCountries({fieldName: 'Country__c'})
            .then(result => {
                if (result && result.length > 0) {
                    this.countryOption = result;
                }

            })
            .catch(error => {
                console.error('Error loadCountryOptions', error);
                this.showToast('Error', 'Failed to load loadCountryOptions', 'error');
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title,
                message: message,
                variant: variant
            })
        );
    }

    /*@wire(getRecord, { recordId: '$recordId', fields: LOCATION_FIELDS })
    locationRecord({ error, data }) {
        console.log('Wire Result:', { error, data });
        if (data && this.mode === 'edit') {
            this.populateLocationData(data);
        } else if (error) {
            this.showToast('Error', 'Failed to load location record', 'error');
        }
    }*/

    connectedCallback() {
        const style = document.createElement('style');
        style.innerHTML = `
                .slds-modal__container {
                    max-width: 90% !important;
                    width: 90% !important;
                }
            `;
        document.head.appendChild(style);
        console.log('RecordId Result accountId:', this.accountId);
        this.loadCountryOptions();
        if(!this.accountId && !this.recordId){
            this.isAccountSelVisible = true;
        }
        if (this.accountId) {
            this.loadAccountRecord();
            this.locationData['Account__c'] = this.accountId;
        }
        if (this.recordId) {
            this.loadLocationRecord();
        }
        this.usStateValuesList = [
        { label: '--None--', value: '' },
        ];
    }


    populateLocationData(record) {
        this.locationData = {
            Name: record.Name || '',
            Account__c: record.Account__c,
            Building_Type__c: record.Building_Type__c || '',
            Sq_ft_per_Floor__c: record.Sq_ft_per_Floor__c || '',
            Number_of_Floors__c: record.Number_of_Floors__c || '',
            Number_of_Closets_per_floor__c: record.Number_of_Closets_per_floor__c || '',
            Wired_ports_per_floor__c: record.Wired_ports_per_floor__c || '',
            addressCountry: record.Address__CountryCode__s || 'United States',
            addressStreet: record.Address__Street__s || '',
            addressCity: record.Address__City__s || '',
            addressState: record.Address__StateCode__s || '',
            addressZip: record.Address__PostalCode__s || '',
            Country__c: record.Country__c || '',
            Floor__c: record.Floor__c || 'ALL',
            Number_of_Users_per_Floor__c: record.Number_of_Users_per_Floor__c || '',
            Additional_information__c: record.Additional_information__c || ''
        };

    }

    handleOnMouseLeaveFloor(event) {
        console.log(event.target.value);
        const fieldName = event.target.dataset.id;
        const value = event.target.value;
        this.locationData[fieldName] = value;
        console.log(JSON.stringify(this.locationData));
        if (fieldName === 'Floor__c') {
            const error = this.validateFloorInput();
            if (error) {
                this.validationErrors = {
                    ...this.validationErrors,
                    floorNumbers: {
                        message: error,
                        recordId: null // or set it if needed
                    }
                };
                this.hasValidationErrors;
            } else {
                // clear the error
                delete this.validationErrors.floorNumbers;
                this.hasValidationErrors;
            }
        }
        this.debounceValidation();
    }

    // Input handlers
    handleInputChange(event) {

        const fieldName = event.target.dataset.id;
        const value = event.target.value;
        this.locationData[fieldName] = value;
        console.log(JSON.stringify(this.locationData));
        // if (fieldName === 'Floor__c') {
        //     const error = this.validateFloorInput();
        //     if (error) {
        //         this.validationErrors = {
        //             ...this.validationErrors,
        //             floorNumbers: {
        //                 message: error,
        //                 recordId: null // or set it if needed
        //             }
        //         };
        //         this.hasValidationErrors;
        //     } else {
        //         // clear the error
        //         delete this.validationErrors.floorNumbers;
        //         this.hasValidationErrors;
        //     }
        // }
        // Clear validation error for this field
        if (this.validationErrors[fieldName]) {
            this.validationErrors = { ...this.validationErrors };
            delete this.validationErrors[fieldName];
            console.log(this.validationErrors);
        }

        // Trigger real-time validation for specific fields
        if (['Name', 'Account__c', 'addressStreet', 'addressState', 'addressCountry'].includes(fieldName)) {
            console.log(fieldName, '-------------fieldName');
            this.debounceValidation();
        }
    }

    handleChangeCountry(event) {
        if (event.target.value) {
            this.isVisibleAddressFields = true;
            if (event.target.value === 'United States') {
                this.isAddressFieldsReadOnly = true;
                this.loadStateListCustomMetadataRecords();
            } else {
                this.isAddressFieldsReadOnly = false;
                this.usStateValuesList = [];
            }
        } else {
            this.isVisibleAddressFields = false;
        }
        this.locationData.Country__c = event.target.value;
        console.log(this.locationData);
    }

    handleAddressChange(event) {
        console.log(JSON.stringify(event.detail));
        if (event.detail.country === 'United States') {
            this.isAddressFieldsReadOnly = true;
        } else {
            this.isAddressFieldsReadOnly = false;
        }
        this.locationData['addressStreet'] = event.detail.street,
            this.locationData['addressCity'] = event.detail.city,
            this.locationData['addressCountry'] = event.detail.country,
            this.locationData['addressState'] = event.detail.province,
            this.locationData['addressZip'] = event.detail.postalCode
        console.log(this.locationData);
        this.debounceValidation();
    }

    async performAddressSearch() {
        try {
            const results = await searchAddresses({ searchTerm: this.searchTerm });
            this.addressSearchResults = results;
            this.showAddressSearch = results.length > 0;
        } catch (error) {
            console.error('Address search error:', error);
        }
    }

    // Debounced validation
    debounceValidation() {
        clearTimeout(this.validationTimeout);
        this.validationTimeout = setTimeout(() => {
            this.performRealTimeValidation();
        }, 500);
    }

    async performRealTimeValidation() {
        console.log('this.locationData' + JSON.stringify(this.locationData));
        if (!this.locationData.Name) {
            return;
        }
        try {
            const tempValidationRequest = {
                locationName: this.locationData.Name,
                accountId: this.locationData.Account__c,
                floorNumbers: this.locationData.Floor__c,
                addressStreet: this.locationData.addressStreet,
                addressState: this.locationData.addressState,
                addressCountry: this.locationData.addressCountry,
                recordId: this.mode === 'edit' ? this.recordId : null
            };
            const validationRequest = JSON.stringify(tempValidationRequest);
            const validationResult = await validateDuplicateLocation({ validationRequest: validationRequest });
            if (validationResult.hasError) {
                console.log(JSON.stringify(validationResult));
                this.validationErrors = {
                    ...this.validationErrors,
                    floorNumbers: {
                        message: validationResult.errorMessage,
                        recordId: validationResult.duplicateRecordId,
                        recordName: validationResult.duplicateRecordName
                    }
                };
            } else {
                this.validationErrors = { ...this.validationErrors };
                delete this.validationErrors.floorNumbers;
            }

            // Additional validation for edit mode
            if (this.mode === 'edit' && this.recordId) {
                const editValidation = await validateLocationEdit({ locationId: this.recordId });
                if (editValidation.hasError) {
                    this.validationErrors = {
                        ...this.validationErrors,
                        editRestriction: {
                            message: editValidation.errorMessage
                        }
                    };
                } else {
                    this.validationErrors = { ...this.validationErrors };
                    delete this.validationErrors.editRestriction;
                }
            }

        } catch (error) {
            console.error('Validation error:', error);
        }
    }

    // Navigation to duplicate record
    navigateToDuplicateRecord() {
        if (this.validationErrors.floorNumbers?.recordId) {
            const Id = this.validationErrors.floorNumbers.recordId;
            const recordUrl = `/lightning/r/${Id}/view`;

            // Open in a new browser tab
            console.log(recordUrl);
            window.open(recordUrl, '_blank');
        }
    }

    validateFloorInput() {
        const floorValue = this.locationData.Floor__c;

        // Allow blank value
        if (!floorValue || floorValue.trim() === '') {
            return null; // No error
        }

        const regex = new RegExp("^(All|(?:-?[0-9]{1,3}(?:\\.[0-9]+)?)(?:,-?[0-9]{1,3}(?:\\.[0-9]+)?)*)$", "i");
        if (!regex.test(floorValue)) {
            return 'Invalid floor format. Use comma-separated numbers or "All".';
        }

        // Now check for duplicates (only if not "All")
        if (floorValue.trim().toLowerCase() !== 'all') {
            const values = floorValue.split(',').map(v => v.trim());
            const seen = new Set();
            for (const val of values) {
                if (seen.has(val)) {
                    return `Duplicate floor number found: ${val}`;
                }
                seen.add(val);
            }
        }

        return null; // No error
    }



    // Form validation
    validateForm() {
        const requiredFields = ['Name', 'Account__c', 'Building_Type__c', 'Number_of_Closets_per_floor__c', 'Sq_ft_per_Floor__c', 'Number_of_Floors__c', 'Wired_ports_per_floor__c', 'addressStreet', 'addressCity', 'addressZip', 'addressCountry', 'Floor__c'];
        let isValid = true;
        const errors = {};

        requiredFields.forEach(field => {
            if (!this.locationData[field]) {
                errors[field] = 'This field is required';
                isValid = false;
            }
        });

        if (this.locationData.addressCountry === 'United States') {
            if (!this.locationData.addressCountry || !this.locationData.addressZip || !this.locationData.addressState || !this.locationData.addressCity || !this.locationData.addressStreet) {
                isValid = false;
            }
        }

        //this.validationErrors = { ...this.validationErrors, ...errors };
        const floorError = this.validateFloorInput();
        if (floorError) {
            isValid = false;
            this.validationErrors = {
                ...this.validationErrors,
                floorNumbers: {
                    message: floorError,
                    recordId: null // or set it if needed
                }
            };
            this.hasValidationErrors;
        } else {
            // clear the error
            delete this.validationErrors.floorNumbers;
            this.hasValidationErrors;
        }



        return isValid && !this.validationErrors.floorNumbers && !this.validationErrors.editRestriction;
    }

    // Save functionality
    async handleSave() {
        if (!this.validateForm()) {

            this.showToast('Error', 'Please enter value for all required fields before saving', 'error');
            return;
        }
        this.debounceValidation();
        this.isLoading = true;
        try {
            const locationRecord = {
                Id: this.mode === 'edit' ? this.recordId : null,
                Name: this.locationData.Name,
                Account__c: this.locationData.Account__c,
                Building_Type__c: this.locationData.Building_Type__c,
                Sq_ft_per_Floor__c: parseFloat(this.locationData.Sq_ft_per_Floor__c),
                Number_of_Floors__c: parseInt(this.locationData.Number_of_Floors__c),
                Number_of_Closets_per_floor__c: parseInt(this.locationData.Number_of_Closets_per_floor__c),
                Wired_ports_per_floor__c: parseInt(this.locationData.Wired_ports_per_floor__c),
                Address__CountryCode__s: this.locationData.addressCountry,
                Address__Street__s: this.locationData.addressStreet,
                Address__City__s: this.locationData.addressCity,
                Address__StateCode__s: this.locationData.addressState,
                Address__PostalCode__s: this.locationData.addressZip,
                Country__c: this.locationData.Country__c,
                Floor__c: this.locationData.Floor__c,
                Number_of_Users_per_Floor__c: parseInt(this.locationData.Number_of_Users_per_Floor__c),
                Additional_information__c: this.locationData.Additional_information__c
            };
            
            const result = await saveLocationRecord({ locationRecord });
          
            if (result.success) {
                this.handleSuccess();
                this.showToast('Success', `Location ${this.mode === 'edit' ? 'updated' : 'created'} successfully`, 'success');
                this.resetForm();
                // if (this.mode === 'create') {
                this[NavigationMixin.Navigate]({
                    type: 'standard__recordPage',
                    attributes: {
                        recordId: result.recordId,
                        actionName: 'view'
                    }
                });
                // } else {
                //     const recordUrl = `/lightning/r/${result.recordId}/view`;
                //     window.location.href = recordUrl;
                // }
                //window.open(recordUrl, '_blank');
            } else {
                this.validationErrors = {
                    ...this.validationErrors,
                    floorNumbers: {
                        message: result.errorMessage,
                        recordId: null // optionally add context here
                    }
                };

                console.log(result.errorMessage);
                //this.showToast('Error', result.errorMessage, 'error');
            }

        } catch (error) {
            this.showToast('Error', 'An unexpected error occurred while saving', 'error');
            console.error('Save error:', error);
        } finally {
            this.isLoading = false;
            
        }
    }

    handleSaveAndNew() {
        // Implementation for Save & New functionality
        this.handleSave().then(() => {
            if (this.mode === 'create') {
                // Reset form for new record
                this.resetForm();
            }
        });
    }

    handleCancel() {
        this.resetForm();
        // Dispatch custom event to parent component or close modal
        this.dispatchEvent(new CustomEvent('cancel'));
    }

    resetForm() {
        this.locationData = {
        Name: '',
        Account__c: '',
        Building_Type__c: '',
        Number_of_Closets_per_floor__c: '',
        Sq_ft_per_Floor__c: '',
        Wired_ports_per_floor__c: '',
        Number_of_Floors__c: '',
        addressCountry: '',
        addressStreet: '',
        addressCity: '',
        addressState: '',
        addressZip: '',
        Country__c: '',
        Floor__c: '',
        Additional_information__c: '',
        Number_of_Users_per_Floor__c: ''
        }
        this.validationErrors = {};
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({
            title,
            message,
            variant
        }));
    }
    showValidationonEdit = false;

    closeToast() {
        this.showValidationonEdit = false;
    }

    handleSuccess(event) {

        // Reset all lightning-input-field values
        const inputFields = this.template.querySelectorAll(
            'lightning-input-field'
        );
        if (inputFields) {
            inputFields.forEach(field => {
                field.reset();
            });
        }

        // Reset combobox, input, address lookup if needed
        this.template.querySelectorAll('lightning-combobox, lightning-input, lightning-input-address')
            .forEach(el => {
                if (el.reset) {
                    el.reset();  // works for input-field
                } else {
                    el.value = null; // for combobox/input/address
                }
            });

        // Clear any tracked variables if you use them (like locationData)
        this.resetForm();
    }

}