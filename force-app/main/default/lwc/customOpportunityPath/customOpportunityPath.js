import { LightningElement, api, wire, track } from 'lwc';
import updateStage from '@salesforce/apex/OpportunityPathController.updateStage';
import updateRequiredFields from '@salesforce/apex/OpportunityPathController.updateRequiredFields';
import searchContacts from '@salesforce/apex/OpportunityPathController.searchContacts';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import OPPORTUNITY_OBJECT from '@salesforce/schema/Opportunity';
import STAGE_NAME_FIELD from '@salesforce/schema/Opportunity.StageName';
import LOSS_REASON_FIELD from '@salesforce/schema/Opportunity.Loss_Reason__c';
import WELCOME_EMAIL_CONTACT_FIELD from '@salesforce/schema/Opportunity.Welcome_Email_Contact__c';
import ACCOUNT_POTENTIAL_ACV_FIELD from '@salesforce/schema/Account.Potential_ACV_Of_Account__c';
import CONTRACT_DATE_FIELD from '@salesforce/schema/Opportunity.Contract_Date__c';
import getStageGuidanceAndKeyFields from '@salesforce/apex/OpportunityPathController.getStageGuidanceAndKeyFields';
import getUserProfileName from '@salesforce/apex/OpportunityPathController.getUserProfileName';
import getOpportunityType from '@salesforce/apex/OpportunityPathController.getOpportunityType';
import updateAccountField from '@salesforce/apex/OpportunityPathController.updateAccountField';
import OPPORTUNITY_STAGES_LABEL from '@salesforce/label/c.Opportunity_Stages'
import getKeyFieldRequirements from '@salesforce/apex/OpportunityPathController.getKeyFieldRequirements';
import getProfileExemptions from '@salesforce/apex/OpportunityPathController.getProfileExemptions';
import TURN_OFF_KEY_FIELD_VALIDATION from '@salesforce/label/c.Turn_off_Key_field_Validation'

const OPPORTUNITY_FIELDS = [
    STAGE_NAME_FIELD,
    WELCOME_EMAIL_CONTACT_FIELD,
    CONTRACT_DATE_FIELD,
    'Opportunity.Account.Potential_ACV_Of_Account__c'
];

export default class CustomOpportunityPath extends LightningElement {
    @api recordId;

    // hardcodedStages = ['Qualifying', 'Discovery', 'Proof of Value', 'Proposing', 'Finalizing', 'Closed'];
    get hardcodedStages() {
        return JSON.parse(OPPORTUNITY_STAGES_LABEL);
    }

    @track currentStage = '';
    @track selectedStage = '';
    @track showClosedModal = false;
    @track closedStatusValue = '';
    @track lossReasonValue = '';
    @track lossReasonMoreDetailsValue = '';
    @track lossReasonOptions = [];

    @track potentialACVValue = '';
    @track welcomeEmailContactValue = '';
    @track currentPotentialACV = null;
    @track currentWelcomeEmailContact = null;
    @track contractDate = null;
    @track isLoading = false;

    @track contactSearchTerm = '';
    @track contactOptions = [];
    @track showContactOptions = false;
    @track selectedContactId = '';
    @track selectedContactName = '';
    @track isContactSearching = false;
    @track isAdminUser = false;
    @track turnOffKeyFieldValidation = TURN_OFF_KEY_FIELD_VALIDATION;
    searchTimeoutId;

    lossReasonsWithoutMoreDetails = ['Inherited From Previous AE - No Notes', 'Duplicate Opportunity'];

    get isClosedSelected() {
        return this.selectedStage === 'Closed';
    }

    get closedStatusOptions() {
        return [
            { label: 'Closed Won', value: 'Closed Won' },
            { label: 'Closed Lost', value: 'Closed Lost' }
        ];
    }

    get displayStages() {
        return this.hardcodedStages.map(stage => {
            if (stage === 'Closed') {
                if (this.currentStage === 'Closed Won' || this.currentStage === 'Closed Lost') {
                    return this.currentStage;
                }
                else if (this.selectedStage === 'Closed Won' || this.selectedStage === 'Closed Lost') {
                    return this.selectedStage;
                }
            }
            return stage;
        });
    }

    get displaySelectedStage() {
        return this.selectedStage;
    }

    get isClosedWon() {
        return this.closedStatusValue === 'Closed Won';
    }

    get isClosedLost() {
        return this.closedStatusValue === 'Closed Lost';
    }

    get showLossReasonMoreDetails() {
        return this.isClosedLost &&
            this.lossReasonValue &&
            !this.lossReasonsWithoutMoreDetails.includes(this.lossReasonValue);
    }

    get isLossReasonMoreDetailsRequired() {
        return this.showLossReasonMoreDetails;
    }

    get showPotentialACVField() {
        return this.currentPotentialACV === null || this.currentPotentialACV === undefined;
    }

    get showWelcomeEmailContactField() {
        return this.currentWelcomeEmailContact === null || this.currentWelcomeEmailContact === undefined;
    }

    get needsRequiredFieldsModal() {
        return this.showPotentialACVField || this.showWelcomeEmailContactField;
    }

    get buttonText() {
        const normalizedCurrent = (this.currentStage === 'Closed Won' || this.currentStage === 'Closed Lost') ? 'Closed' : this.currentStage;
        const normalizedSelected = (this.selectedStage === 'Closed Won' || this.selectedStage === 'Closed Lost') ? 'Closed' : this.selectedStage;

        if (normalizedSelected === normalizedCurrent) {
            return 'Mark Status as Complete';
        } else {
            return 'Mark as Current Stage';
        }
    }

    get showCheckIcon() {
        const normalizedCurrent = (this.currentStage === 'Closed Won' || this.currentStage === 'Closed Lost') ? 'Closed' : this.currentStage;
        const normalizedSelected = (this.selectedStage === 'Closed Won' || this.selectedStage === 'Closed Lost') ? 'Closed' : this.selectedStage;

        return normalizedSelected === normalizedCurrent;
    }

    get contactLookupContainerClass() {
        return `slds-combobox slds-dropdown-trigger slds-dropdown-trigger_click ${this.showContactOptions ? 'slds-is-open' : ''}`;
    }

    get hasContactOptions() {
        return this.contactOptions && this.contactOptions.length > 0;
    }

    isMovingToPreviousStage(fromStage, toStage) {
        const normalizedFromStage = (fromStage === 'Closed Won' || fromStage === 'Closed Lost') ? 'Closed' : fromStage;
        const normalizedToStage = (toStage === 'Closed Won' || toStage === 'Closed Lost') ? 'Closed' : toStage;

        const fromIndex = this.hardcodedStages.indexOf(normalizedFromStage);
        const toIndex = this.hardcodedStages.indexOf(normalizedToStage);

        return toIndex < fromIndex;
    }

    async checkIfUserCanSkipStages() {
        try {
            if (!this.userProfileName) {
                this.userProfileName = await getUserProfileName();
            }

            const exemptionRecords = await getProfileExemptions();
            const allowedProfiles = exemptionRecords.map(prof => prof.Profile_for_Skip_Stage__c);

            // Check if current user's profile matches any of the profiles in metadata
            this.isAdminUser = allowedProfiles.includes(this.userProfileName);

            console.log('Current User Profile:', this.userProfileName);
            console.log('Allowed Profiles from Metadata:', allowedProfiles);
            console.log('Can Skip Stages:', this.isAdminUser);

            return this.isAdminUser;
        } catch (error) {
            console.error('Error checking skip stage permissions:', error);
            this.isAdminUser = false;
            return false;
        }
    }

    async isValidStageTransition(fromStage, toStage) {
        // Allow Closed Lost from any stage
        await this.checkIfUserCanSkipStages();

        // Allow admin users to skip stages
        // if (this.isAdminUser) {
        //     return true;
        // }

        if (toStage === 'Closed Lost' || this.isAdminUser) {
            return true;
        }

        // Normalize closed stages for comparison
        const normalizedFromStage = (fromStage === 'Closed Won' || fromStage === 'Closed Lost') ? 'Closed' : fromStage;
        const normalizedToStage = (toStage === 'Closed Won' || toStage === 'Closed Lost') ? 'Closed' : toStage;

        const fromIndex = this.hardcodedStages.indexOf(normalizedFromStage);
        const toIndex = this.hardcodedStages.indexOf(normalizedToStage);

        // Allow moving to the same stage or the next stage in sequence
        return toIndex <= fromIndex + 1;
    }

    getStageValidationMessage(fromStage, toStage) {
        const normalizedFromStage = (fromStage === 'Closed Won' || fromStage === 'Closed Lost') ? 'Closed' : fromStage;
        const normalizedToStage = (toStage === 'Closed Won' || toStage === 'Closed Lost') ? 'Closed' : toStage;

        const fromIndex = this.hardcodedStages.indexOf(normalizedFromStage);
        const toIndex = this.hardcodedStages.indexOf(normalizedToStage);

        if (toIndex > fromIndex + 1) {
            const expectedNextStage = this.hardcodedStages[fromIndex + 1];
            return `You cannot skip stages. Please complete "${expectedNextStage}" before moving to "${toStage}".`;
        }

        return 'Invalid stage transition.';
    }

    @wire(getRecord, { recordId: '$recordId', fields: OPPORTUNITY_FIELDS })
    wiredRecord({ data, error }) {
        if (data) {
            const actualStage = getFieldValue(data, STAGE_NAME_FIELD);
            this.currentStage = actualStage;
            if (!this.selectedStage) {
                this.selectedStage = actualStage;
            }

            this.contractDate = getFieldValue(data, CONTRACT_DATE_FIELD);
            this.currentWelcomeEmailContact = getFieldValue(data, WELCOME_EMAIL_CONTACT_FIELD);
            this.currentPotentialACV = data.fields?.Account?.value?.fields?.Potential_ACV_Of_Account__c?.value;

            this.updatePathUI();

            this.loadGuidanceAndKeyFields(this.selectedStage || actualStage);
            this.checkIfUserCanSkipStages();
        } else if (error) {
            console.error('Error loading record:', error);
        }
    }

    @wire(getObjectInfo, { objectApiName: OPPORTUNITY_OBJECT })
    opportunityObjectInfo;

    @wire(getPicklistValues, {
        recordTypeId: '$opportunityObjectInfo.data.defaultRecordTypeId',
        fieldApiName: LOSS_REASON_FIELD
    })
    lossReasonPicklistValues({ data, error }) {
        if (data) {
            this.lossReasonOptions = data.values.map(item => ({
                label: item.label,
                value: item.value
            }));
        } else if (error) {
            console.error('Error loading Loss Reason picklist values:', error);
        }
    }

    handleStageClick(event) {
        const stage = event.currentTarget.dataset.stage;
        this.selectedStage = stage;
        this.closedStatusValue = '';
        this.lossReasonValue = '';
        this.lossReasonMoreDetailsValue = '';
        this.updatePathUI();

        this.loadGuidanceAndKeyFields(stage);
    }

    handleClosedStageClick() {
        this.closedStatusValue = 'Closed Won';
        this.showClosedModal = true;
    }

    handleClosedStatusChange(event) {
        this.closedStatusValue = event.detail.value;
        if (this.closedStatusValue === 'Closed Won') {
            this.lossReasonValue = '';
            this.lossReasonMoreDetailsValue = '';
        }
    }

    handleLossReasonChange(event) {
        this.lossReasonValue = event.detail.value;
        this.lossReasonMoreDetailsValue = '';
    }

    handleLossReasonMoreDetailsChange(event) {
        this.lossReasonMoreDetailsValue = event.detail.value;
    }

    handlePotentialACVChange(event) {
        this.potentialACVValue = event.detail.value;
    }

    handleContactSearch(event) {
        const searchTerm = event.target.value;
        this.contactSearchTerm = searchTerm;

        if (this.searchTimeoutId) {
            clearTimeout(this.searchTimeoutId);
        }

        this.searchTimeoutId = setTimeout(() => {
            if (searchTerm.length >= 2) {
                this.performContactSearch(searchTerm);
            } else {
                this.contactOptions = [];
                this.showContactOptions = false;
            }
        }, 300);
    }

    handleContactSearchFocus() {
        this.showContactOptions = true;

        // If no search term, fetch recent contacts
        if (!this.contactSearchTerm || this.contactSearchTerm.trim().length === 0) {
            this.performContactSearch('');
        } else if (this.contactSearchTerm.length >= 2) {
            this.performContactSearch(this.contactSearchTerm);
        }
    }

    handleContactSearchBlur() {
        setTimeout(() => {
            this.showContactOptions = false;
        }, 200);
    }

    async performContactSearch(searchTerm) {
        this.isContactSearching = true;
        this.showContactOptions = true;

        try {
            const result = await searchContacts({ searchTerm: searchTerm });
            this.contactOptions = result || [];
        } catch (error) {
            console.error('Error searching contacts:', error);
            this.contactOptions = [];
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Error searching contacts',
                variant: 'error'
            }));
        } finally {
            this.isContactSearching = false;
        }
    }

    handleContactSelect(event) {
        const contactId = event.currentTarget.dataset.contactId;
        const contactName = event.currentTarget.dataset.contactName;

        this.selectedContactId = contactId;
        this.selectedContactName = contactName;
        this.welcomeEmailContactValue = contactId;
        this.contactSearchTerm = contactName;
        this.showContactOptions = false;
    }

    handleContactRemove() {
        this.selectedContactId = '';
        this.selectedContactName = '';
        this.welcomeEmailContactValue = '';
        this.contactSearchTerm = '';
    }

    closeRequiredFieldsModal() {
        this.potentialACVValue = '';
        this.welcomeEmailContactValue = '';
        this.selectedContactId = '';
        this.selectedContactName = '';
        this.contactSearchTerm = '';
        this.contactOptions = [];
        this.showContactOptions = false;
    }

    async shouldRunKeyFieldValidation(opportunityType, userProfileName) {
        const [requirementRecords, exemptionRecords] = await Promise.all([
            getKeyFieldRequirements(),
            getProfileExemptions()
        ]);

        const requiredTypes = requirementRecords.map(req => req.Type__c);
        const exemptProfiles = exemptionRecords.map(prof => prof.Profile_Name__c);

        return requiredTypes.includes(opportunityType) && !exemptProfiles.includes(userProfileName);
    }

    async saveRequiredFields() {
        this.isLoading = true;

        const fieldsToValidate = [];

        if (this.showPotentialACVField && !this.potentialACVValue) {
            fieldsToValidate.push('Potential ACV Of Account');
        }

        if (this.showWelcomeEmailContactField && !this.welcomeEmailContactValue) {
            fieldsToValidate.push('Welcome Email Contact');
        }

        if (fieldsToValidate.length > 0) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: `Please fill in the following required fields: ${fieldsToValidate.join(', ')}`,
                variant: 'error'
            }));
            this.isLoading = false;
            return;
        }

        // Add this check for Finalizing stage & missing Contract Date
        // if (this.selectedStage === 'Finalizing' && !this.contractDate) {
        //     this.dispatchEvent(new ShowToastEvent({
        //         title: 'Missing Term Start Date',
        //         message: 'Please populate Term Start Date prior to submitting the Pricing Approval Form.',
        //         variant: 'error'
        //     }));
        //     this.isLoading = false;
        //     return;
        // }


        try {
            await updateRequiredFields({
                opportunityId: this.recordId,
                potentialACV: this.potentialACVValue || null,
                welcomeEmailContactId: this.welcomeEmailContactValue || null
            });

            if (!this.userProfileName) {
                this.userProfileName = await getUserProfileName();
            }
            if (!this.opportunityType) {
                this.opportunityType = await getOpportunityType({ opportunityId: this.recordId });
            }

            const shouldValidate = await this.shouldRunKeyFieldValidation(this.opportunityType, this.userProfileName);
            // Check key fields validation for New Business opportunities
            if (shouldValidate && !this.isMovingToPreviousStage(this.currentStage, this.selectedStage)) {
                const fieldCheckResult = await getStageGuidanceAndKeyFields({
                    stageName: this.currentStage,
                    opportunityId: this.recordId
                });

                if (fieldCheckResult.missingFields && fieldCheckResult.missingFields.length > 0 && this.turnOffKeyFieldValidation === 'False') {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Missing Required Fields',
                        message: 'Please complete the key fields before moving to next stage!',
                        variant: 'error'
                    }));
                    this.isLoading = false;
                    return;
                }
            }

            await updateStage({
                opportunityId: this.recordId,
                newStage: this.selectedStage,
                lossReason: null,
                lossReasonMoreDetails: null
            });

            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: `Required fields updated and stage moved to ${this.selectedStage}`,
                variant: 'success'
            }));

            this.currentStage = this.selectedStage;

            this.updatePathUI();

            eval("$A.get('e.force:refreshView').fire();");

        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: error.body?.message || 'Error updating fields and stage',
                variant: 'error'
            }));
        } finally {
            this.isLoading = false;
        }
    }

    closeModal() {
        this.showClosedModal = false;
        this.closedStatusValue = '';
        this.lossReasonValue = '';
        this.lossReasonMoreDetailsValue = '';
    }

    async saveClosedStatus() {
        this.showClosedModal = false;
        this.isLoading = true;

        if (!this.closedStatusValue) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please select a Closed status.',
                variant: 'error'
            }));
            this.isLoading = false;
            return;
        }

        const isValid = await this.isValidStageTransition(this.currentStage, this.closedStatusValue);
        if (!isValid) {
            const message = await this.getStageValidationMessage(this.currentStage, this.closedStatusValue);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Invalid Stage Transition',
                message: message || 'Invalid stage transition.',
                variant: 'error'
            }));
            this.isLoading = false;
            return;
        }


        if (this.closedStatusValue === 'Closed Lost' && !this.lossReasonValue) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Loss Reason is required when selecting Closed Lost.',
                variant: 'error'
            }));
            this.isLoading = false;
            return;
        }

        if (this.isLossReasonMoreDetailsRequired && !this.lossReasonMoreDetailsValue) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Loss Reason More Details is required for the selected loss reason.',
                variant: 'error'
            }));
            this.isLoading = false;
            return;
        }



        try {

            if (!this.userProfileName) {
                this.userProfileName = await getUserProfileName();
            }
            if (!this.opportunityType) {
                this.opportunityType = await getOpportunityType({ opportunityId: this.recordId });
            }

            const shouldValidate = await this.shouldRunKeyFieldValidation(this.opportunityType, this.userProfileName);
            // Check key fields validation for New Business opportunities
            if (shouldValidate && !this.isMovingToPreviousStage(this.currentStage, this.closedStatusValue)) {
                const fieldCheckResult = await getStageGuidanceAndKeyFields({
                    stageName: this.currentStage, // Use closedStatusValue (Closed Won/Closed Lost)
                    opportunityId: this.recordId
                });

                if (this.closedStatusValue != 'Closed Lost' && fieldCheckResult.missingFields && fieldCheckResult.missingFields.length > 0 && this.turnOffKeyFieldValidation === 'False') {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Missing Required Fields',
                        message: 'Please complete the key fields before moving to next stage!',
                        variant: 'error'
                    }));
                    this.isLoading = false;
                    return;
                }
            }

            await updateStage({
                opportunityId: this.recordId,
                newStage: this.closedStatusValue,
                lossReason: this.lossReasonValue,
                lossReasonMoreDetails: this.lossReasonMoreDetailsValue || null
            });

            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: `Stage updated to ${this.closedStatusValue}`,
                variant: 'success'
            }));

            this.currentStage = 'Closed';
            this.selectedStage = this.closedStatusValue;

            this.updatePathUI();

            eval("$A.get('e.force:refreshView').fire();");

        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: error.body?.message || 'Error updating stage',
                variant: 'error'
            }));
        } finally {
            this.isLoading = false;
        }
    }

    async handleMarkComplete() {
        this.isLoading = true;
        try {
            if (this.selectedStage === 'Closed') {
                this.showClosedModal = true;
                this.isLoading = false;
                return;
            }

            const isValid = await this.isValidStageTransition(this.currentStage, this.selectedStage);
            if (!isValid) {
                const message = await this.getStageValidationMessage(this.currentStage, this.selectedStage);
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Invalid Stage Transition',
                    message: message || 'Invalid stage transition.',
                    variant: 'error'
                }));
                this.isLoading = false;
                return;
            }


            if (!this.userProfileName) {
                this.userProfileName = await getUserProfileName();
            }
            if (!this.opportunityType) {
                this.opportunityType = await getOpportunityType({ opportunityId: this.recordId });
            }

            // Now check the condition before firing validation
            //if (this.userProfileName === 'AE' && this.opportunityType === 'New Business') {
            const shouldValidate = await this.shouldRunKeyFieldValidation(this.opportunityType, this.userProfileName);
            if (shouldValidate && !this.isMovingToPreviousStage(this.currentStage, this.selectedStage)) {

                const fieldCheckResult = await getStageGuidanceAndKeyFields({
                    stageName: this.currentStage,
                    opportunityId: this.recordId
                });

                if (fieldCheckResult.missingFields && fieldCheckResult.missingFields.length > 0 && this.turnOffKeyFieldValidation === 'False') {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Missing Required Fields',
                        message: 'Please complete the key fields before moving to next stage!',
                        variant: 'error'
                    }));
                    this.isLoading = false;
                    return;
                }
            }

            const normalizedCurrent = (this.currentStage === 'Closed Won' || this.currentStage === 'Closed Lost') ? 'Closed' : this.currentStage;
            const normalizedSelected = (this.selectedStage === 'Closed Won' || this.selectedStage === 'Closed Lost') ? 'Closed' : this.selectedStage;

            if (normalizedSelected === normalizedCurrent) {
                const currentIndex = this.hardcodedStages.indexOf(normalizedCurrent);
                if (currentIndex < this.hardcodedStages.length - 1) {
                    const nextStage = this.hardcodedStages[currentIndex + 1];

                    // if ((nextStage === 'Proposing' || nextStage === 'Finalizing') && this.needsRequiredFieldsModal) {
                    //     this.selectedStage = nextStage;
                    //     this.showRequiredFieldsModal = true;
                    //     this.isLoading = false;
                    //     return;
                    // }

                    await updateStage({ opportunityId: this.recordId, newStage: nextStage });

                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Success',
                        message: `Stage completed and moved to ${nextStage}`,
                        variant: 'success'
                    }));

                    this.currentStage = nextStage;
                    this.selectedStage = nextStage;
                } else {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Info',
                        message: 'This is the final stage. Use Closed options to complete.',
                        variant: 'info'
                    }));
                }
            } else {
                await updateStage({
                    opportunityId: this.recordId, newStage: this.selectedStage, lossReason: null,
                    lossReasonMoreDetails: null
                });

                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: `Stage updated to ${this.selectedStage}`,
                    variant: 'success'
                }));

                this.currentStage = this.selectedStage;
            }

            this.updatePathUI();
            eval("$A.get('e.force:refreshView').fire();");

        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: error.body?.message || 'Error updating stage',
                variant: 'error'
            }));
        } finally {
            this.isLoading = false;
        }
    }

    renderedCallback() {
        if (this.currentStage) {
            this.updatePathUI();
        }
    }

    updatePathUI() {
        const pathItems = this.template.querySelectorAll('.slds-path__item');
        const selectedNormalized = (this.selectedStage === 'Closed Won' || this.selectedStage === 'Closed Lost') ? 'Closed' : this.selectedStage;
        const selectedIndex = this.hardcodedStages.indexOf(selectedNormalized);

        const isClosedWon = this.currentStage === 'Closed Won';
        const isClosedLost = this.currentStage === 'Closed Lost';
        const closedIndex = this.hardcodedStages.indexOf('Closed');

        pathItems.forEach((item, index) => {
            const link = item.querySelector('.slds-path__link');
            const assistiveText = item.querySelector('.slds-assistive-text');

            item.className = 'slds-path__item';

            // Handle Closed Lost logic
            if (isClosedLost) {
                item.classList.add('slds-is-incomplete', 'runtime_sales_pathassistantPathAssistantTab');

                if (index === closedIndex) {
                    item.classList.add('slds-is-current', 'slds-is-lost', 'slds-is-active');
                }
            }
            // Handle Closed Won logic
            else if (isClosedWon) {
                item.classList.add('slds-is-complete', 'runtime_sales_pathassistantPathAssistantTab');

                if (index === closedIndex) {
                    item.classList.add('slds-is-current', 'slds-is-won', 'slds-is-active');
                }
            }
            // Handle normal progression logic
            else {
                const currentIndex = this.hardcodedStages.indexOf(this.currentStage);
                if (index < currentIndex) {
                    item.classList.add('slds-is-complete');
                } else if (index === currentIndex) {
                    item.classList.add('slds-is-current');
                } else {
                    item.classList.add('slds-is-incomplete');
                }
            }

            // Handle selected stage styling
            if (index === selectedIndex) {
                item.classList.add('slds-is-active', 'runtime_sales_pathassistantPathAssistantTab');
                link?.setAttribute('aria-selected', 'true');
                link?.setAttribute('tabindex', '-1');

                if (!assistiveText) {
                    const stageSpan = item.querySelector('.slds-path__stage');
                    const newAssistiveText = document.createElement('span');
                    newAssistiveText.className = 'slds-assistive-text';
                    newAssistiveText.textContent = 'Selected Stage:';
                    stageSpan.appendChild(newAssistiveText);
                }
            } else {
                link?.setAttribute('aria-selected', 'false');
                link?.setAttribute('tabindex', '-1');
                assistiveText?.remove();
            }
        });
    }

    @track guidanceText = '';
    @track keyFields = [];
    @track isEditMode = false;

    // Call when stage is selected
    async loadGuidanceAndKeyFields(stageName) {
        // this.isLoading = true;
        try {
            //this.currentStageName = stageName;

            const result = await getStageGuidanceAndKeyFields({
                stageName,
                opportunityId: this.recordId
            });

            // Process fields to add type helpers
            if (result.keyFields.length > 0) {
                this.keyFields = result.keyFields.map(field => ({
                    ...field,
                    fieldType: field.fieldType.toLowerCase(),
                    isCheckbox: field.fieldType === 'BOOLEAN',
                    isAccountField: field.isAccountField === true

                }));
            } else {
                this.keyFields = false;
                this.isEditMode = false;
            }

            this.guidanceText = result.guidance;

            console.log('Processed keyFields:', this.keyFields);
        } catch (error) {
            console.error('Error fetching guidance and key fields:', error);
        } finally {
            this.isLoading = false;
        }
    }

    handleEditClick() {
        this.isEditMode = true;
    }

    handleCancel() {
        this.isEditMode = false;
        this.isEditclick = false;
    }

    handleCustomSave() {
        this.isLoading = true;

        // Find the <lightning-record-edit-form> element and submit it
        const editForm = this.template.querySelector('lightning-record-edit-form');
        if (editForm) {
            editForm.submit();
        } else {
            this.isLoading = false; // Fallback in case the form isn't found
        }
    }

    async handleSuccess(event) {
        this.isLoading = false;
        this.isEditMode = false;
        this.isEditclick = false;

        await this.updateAccountFields();

        this.loadGuidanceAndKeyFields(this.selectedStage)
            .then(() => {
                console.log('keyFields after refresh:', this.keyFields);
                this.updatePathUI();
            });

        //this.dispatchEvent(new CustomEvent('refresh', { bubbles: true, composed: true }));

        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Fields updated successfully',
                variant: 'success'
            })
        );

    }

    handleError(event) {
        console.error('Error saving fields:', event.detail);
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: 'Error updating fields: ' + event.detail.message,
                variant: 'error'
            })
        );
    }

    connectedCallback() {
        const savedState = localStorage.getItem('openKeyFields');
        if (savedState !== null) {
            this.openKeyFields = JSON.parse(savedState);
        }
    }

    get shouldShowKeyFieldsSection() {
        const hasKeyFields = Array.isArray(this.keyFields) && this.keyFields.length > 0;
        const hasGuidance = this.guidanceText && this.guidanceText.trim() !== '';
        return this.openKeyFields && (hasKeyFields || hasGuidance);
    }

    @track openKeyFields = false;
    handleToggle() {
        this.openKeyFields = !this.openKeyFields;
        localStorage.setItem('openKeyFields', JSON.stringify(this.openKeyFields));
    }

    get toggleIcon() {
        return this.openKeyFields ? 'utility:chevrondown' : 'utility:chevronright';
    }

    get toggleButtonTitle() {
        return this.openKeyFields ? 'Show Less' : 'Show More';
    }

    @track isEditclick = false;
    handleStandardEdit() {
        this.isEditclick = true;
    }

    get guidanceColumnClass() {
        // If keyFields exist, guidance takes half width with left padding
        // If no keyFields, guidance takes full width with no padding
        return this.keyFields && this.keyFields.length > 0
            ? 'slds-col slds-size_1-of-2 slds-p-left_small'
            : 'slds-col slds-size_1-of-1';
    }

    @track accountId = '';
    @track accountPotentialACVValue = '';

    @wire(getRecord, { recordId: '$recordId', fields: ['Opportunity.AccountId', 'Opportunity.Account.Potential_ACV_Of_Account__c'] })
    wiredOpportunity({ data, error }) {
        if (data) {
            this.accountId = data.fields.AccountId.value;
            this.accountPotentialACVValue = data.fields.Account.value.fields.Potential_ACV_Of_Account__c.value;
        } else if (error) {
            console.error('Error fetching Account:', error);
        }
    }
    @track accPotentialACVValue = '';
    handleAccountACVChange(event) {
        this.accPotentialACVValue = event.target.value;
        console.log('this.accPotentialACVValue@', this.accPotentialACVValue);
    }

    async updateAccountFields() {
        try {
            // Check if we have account fields that need updating
            const hasAccountFields = this.keyFields.some(field => field.isAccountField);

            if (hasAccountFields && this.accountId && this.accPotentialACVValue !== null) {
                await updateAccountField({
                    accountId: this.accountId,
                    potentialACV: parseFloat(this.accPotentialACVValue) || null
                });

                console.log('Account fields updated successfully');
            }
        } catch (error) {
            console.error('Error updating account fields:', error);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Warning',
                    message: 'Opportunity updated but there was an issue updating account fields: ' + error.body?.message,
                    variant: 'warning'
                })
            );
        }
    }

}