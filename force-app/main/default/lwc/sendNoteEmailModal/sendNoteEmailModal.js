import { LightningElement, api, track } from 'lwc';
import getNotes from '@salesforce/apex/NoteUtil.getNotes';
import sendEmailApex from '@salesforce/apex/NoteUtil.sendEmail';
import getUsersForLookup from '@salesforce/apex/NoteUtil.getUsersForLookup';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';

export default class SendNoteEmailModal extends LightningElement {
    @api recordId;
    @track notes = [];
    searchKey = '';
    selectedNoteIds = [];
    hideCheckbox = false;

    isLoading = true; 

    columns = [
        { label: 'Title', fieldName: 'Name', wrapText: true },
        { label: 'Description', fieldName: 'Description__c', wrapText: true },
        { label: 'Created By', fieldName: 'CreatedByName', wrapText: true },
        { label: 'Created Date', fieldName: 'CreatedDate', type: 'date' }
    ];

    connectedCallback() {
        this.loadNotes();
        this.loadUsers();
    }

    get noNotesFound() {
        return !this.isLoading && this.notes.length === 0;
    }

    loadNotes() {
        this.isLoading = true;

        setTimeout(() => {
            getNotes({
                parentId: this.recordId,
                searchKey: this.searchKey
            })
                .then(result => {
                    this.notes = result.map(note => {
                        return {
                            Id: note.Id,
                            Name: note.Name,
                            Description__c: note.Description__c,
                            CreatedDate: note.CreatedDate,
                            CreatedByName: note.CreatedBy ? note.CreatedBy.Name : ''
                        };
                    });
                })
                .catch(error => {
                    console.log('Error loading notes:', error);
                    this.showToast('Error', 'Failed to load notes', 'error');
                })
                .finally(() => {
                    this.isLoading = false;
                });
        }, 1000);
    }

    dropdownOpen = false;
    selectedNoteId = null;
    selectedNoteName = '';

    openDropdown() {
        this.dropdownOpen = true;
        this.loadNotes();
    }

    closeDropdown() {
        setTimeout(() => {
            this.dropdownOpen = false;
        }, 500);
    }

    handleSearch(event) {
        this.searchKey = event.target.value;
        this.selectedNoteName = event.target.value; 
        this.selectedNoteId = null;
        this.dropdownOpen = true;
        this.loadNotes();
    }

    selectNote(event) {
        this.selectedNoteId = event.currentTarget.dataset.id;
        this.selectedNoteName = event.currentTarget.dataset.name;
        this.dropdownOpen = false;
    }

   handleSendEmail() {
    if (!this.selectedNoteId) {
        this.showToast('Error', 'Please select a note.', 'error');
        return;
    }

    if (!this.selectedUsers.length && !this.defaultUsers.length) {
        this.showToast('Error', 'Please select at least one recipient.', 'error');
        return;
    }

    // User Ids (ONLY users with Ids)
    const userIds = [
        ...this.selectedUsers
            .filter(u => u.Id)
            .map(u => u.Id),

        ...this.defaultUsers
            .filter(u => u.isUser && u.Id)
            .map(u => u.Id)
    ];

    // Email-only defaults (no User record)
    const extraEmails = this.defaultUsers
        .filter(u => !u.isUser && u.Email)
        .map(u => u.Email);

    sendEmailApex({
        noteIds: [this.selectedNoteId],
        toAddresses: userIds,
        extraEmails: extraEmails
    })
        .then(() => {
            this.showToast('Success', 'Email sent successfully!', 'success');
            this.closeAction();
        })
        .catch(error => {
            console.error(error);
            this.showToast(
                'Error',
                error?.body?.message || 'Failed to send email',
                'error'
            );
        });
}

    closeAction() {
        this.dispatchEvent(new CloseActionScreenEvent());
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

    @track userSearchTerm = '';
    @track showResults = false;
    @track filteredUserOptions = [];
    @track selectedUsers = [];
    @track defaultUsers = [];
    @track allUserOptions = [];

    handleUserSearch(event) {
        this.userSearchTerm = event.target.value.toLowerCase();
        if (this.userSearchTerm.length > 0) {
            this.filteredUserOptions = this.allUserOptions.filter(u =>
                u.label.toLowerCase().includes(this.userSearchTerm) &&
                !this.selectedUsers.some(su => su.Id === u.value) &&
                !this.defaultUsers.some(du => du.Id === u.value)
            );
            this.showResults = this.filteredUserOptions.length > 0;
        } else {
            this.showResults = false;
        }
    }

    handleSelectUser(event) {
        const userId = event.currentTarget.dataset.id;
        const user = this.allUserOptions.find(u => u.value === userId);
        if (user) {
            this.selectedUsers = [
                ...this.selectedUsers,
                {
                    Id: user.value,
                    displayLabel: user.label,
                    Email: user.rawEmail
                }
            ];
        }
        this.userSearchTerm = '';
        this.showResults = false;
    }

    handleRemoveUser(event) {
        const userIdToRemove = event.detail.name;
        this.selectedUsers = this.selectedUsers.filter(user => user.Id !== userIdToRemove);
    }

    get hasFilteredUsers() {
        return this.filteredUserOptions && this.filteredUserOptions.length > 0;
    }

    loadUsers() {
        getUsersForLookup()
            .then(result => {
                console.log('=== START loadUsers ===');
                console.log('Result from Apex:', JSON.stringify(result));
                
                if (result && result.users) {
                    // Build user options for search
                    this.allUserOptions = result.users
                        .filter(u => u.Email)
                        .map(u => {
                            return {
                                label: `${u.Name || ''}${u.Email ? ' <' + u.Email + '>' : ''}`,
                                value: u.Id,
                                rawEmail: u.Email
                            };
                        });

                    console.log('All user options count:', this.allUserOptions.length);

                    // Set default users directly from Apex response
                    if (result.defaultUsers && result.defaultUsers.length > 0) {
                        this.defaultUsers = result.defaultUsers.map(u => {
    return {
        Id: u.Id, // may be null
        displayLabel: u.isUser
            ? `${u.Name} <${u.Email}>`
            : u.Email, // email-only
        Email: u.Email,
        isUser: u.isUser
    };
});
                        
                        console.log('Default users set - Count:', this.defaultUsers.length);
                        console.log('Default users:', JSON.stringify(this.defaultUsers));
                    } else {
                        console.log('No default users returned from Apex');
                    }
                    
                    console.log('=== END loadUsers ===');
                }
            })
            .catch(error => {
                console.error('Error loading users:', error);
                console.error('Error details:', JSON.stringify(error));
                this.showToast('Error', 'Failed to load users', 'error');
            });
    }
}