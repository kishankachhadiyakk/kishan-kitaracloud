({
    extractAccountId: function(inContextOfRef) {
        try {
            var cleanRef = inContextOfRef.startsWith('1.') ? inContextOfRef.substring(2) : inContextOfRef;
            var decodedContext = atob(cleanRef);
            var contextObject = JSON.parse(decodedContext);
            return contextObject.attributes.recordId;
        } catch (error) {
            console.error("Error extracting Account ID: ", error);
            return null;
        }
    },
    
    initializeComponent: function(component) {
        try {
            console.log('Initializing component...');
            component.set("v.isLoading", true);
            
            // Reset initialization flag
            component.set("v.initialized", false);
            
            // Generate new timestamp for uniqueness
            component.set("v.timestamp", Date.now().toString());          
            
            var recordId = component.get("v.recordId");
            
            if (recordId) {
                // Edit mode - recordId exists
                component.set("v.mode", "edit");
                component.set("v.isModalOpen", true);
                console.log("Edit mode for record: " + recordId);
            } else {
                // Create mode
                component.set("v.mode", "create");
                console.log("Create mode");
                component.set("v.isModalOpen", true);
                var pageReference = component.get("v.pageReference");
                
                if (pageReference && pageReference.state && pageReference.state.inContextOfRef) {
                    var accountId = this.extractAccountId(pageReference.state.inContextOfRef);
                    
                    if (accountId) {
                        component.set("v.accountId", accountId);
                        console.log("Account ID from Aura: " + accountId);
                    }
                }
            }
            
            component.set("v.initialized", true);
            setTimeout(function() {
                if (component.isValid()) {
                    component.set("v.isLoading", false);
                }
            }, 500);
            console.log('Component initialization completed');
            
        } catch (error) {
            component.set("v.isLoading", false);
            console.error("Error in initializeComponent: ", error);
        }
    },
    
    resetComponent: function(component) {
        try {
            console.log('Resetting component state...');
            component.set("v.isLoading", true);
            // Reset all attributes to default values
            component.set("v.initialized", false);
            component.set("v.isModalOpen", false);
            component.set("v.timestamp", "");
            
            // Clear any cached data but don't set to null as they might be needed for navigation
            // component.set("v.accountId", null);
            // component.set("v.recordId", null);
            
            // Force refresh of child component
            var wrapper = component.find("wrapper");
            if (wrapper) {
                // Destroy and recreate wrapper component reference
                $A.util.addClass(wrapper, "slds-hide");
                
                setTimeout(function() {
                    if (component.isValid()) {
                        $A.util.removeClass(wrapper, "slds-hide");
                         
                    }
                }, 50);
            }
            component.set("v.isLoading", false);
            console.log('Component reset completed');
            
        } catch (e) {
             component.set("v.isLoading", false);
            console.error("Reset component error: ", e);
        }
    }
})