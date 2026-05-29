({
    doInit: function(component, event, helper) {
        console.log('doInit called - timestamp: ' + Date.now());
        helper.initializeComponent(component);
    },
    
    showSpinner: function(component, event, helper) {
        // Optional: Handle loading state
        //component.set("v.isLoading", true);
    },
    
    hideSpinner: function(component, event, helper) {
        // Reinitialize when component is done loading
         //component.set("v.isLoading", false);
        if (!component.get("v.initialized")) {
            helper.initializeComponent(component);
        }
    },
    
    closeAction: function(component, event, helper) {
        // First hide the modal
        component.set("v.isModalOpen", false);
        
        // Add a small delay to allow modal to close gracefully
        setTimeout(function() {
            var navService = component.find("navService");
            var accountId = component.get("v.accountId");
            var recordId = component.get("v.recordId");
            
            // Reset component state
            helper.resetComponent(component);
            
            // Navigation logic
            if (accountId) {
                var pageReference = {
                    type: "standard__recordRelationshipPage",
                    attributes: {
                        recordId: accountId,
                        objectApiName: "Account",
                        relationshipApiName: "Locations__r",
                        actionName: "view"
                    },
                    state: {}
                };
                navService.navigate(pageReference);
            } else if (recordId) {
                // Try to close quick action first
                var closeActionEvent = $A.get("e.force:closeQuickAction");
                if (closeActionEvent) {
                    closeActionEvent.fire();
                } 
                // Fallback navigation
                var pageReference = {
                    type: "standard__recordPage",
                    attributes: {
                        recordId: recordId,
                        actionName: "view"
                    }
                };
                navService.navigate(pageReference);
                
            }else if(!accountId && !recordId){
                window.history.back();
            }
        }, 300);
    }
})