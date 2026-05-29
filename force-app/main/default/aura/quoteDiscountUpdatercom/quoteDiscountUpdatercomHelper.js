// QuoteDiscountUpdaterHelper.js
({
    updateQuoteDiscounts : function(component) {
        // Update message to show what's happening
        component.set("v.currentMessage", "Additional discount is updating on quote lines...");
        
        let updateAction = component.get("c.updateQuoteLines");
        updateAction.setParams({ quoteId : component.get("v.recordId") });
        
        updateAction.setCallback(this, function(response) {
            if(response.getState() === "SUCCESS") {
                // Show success message briefly before redirect
                component.set("v.currentMessage", "Additional discount is updating on quote lines...");
                
                // Add a delay before redirecting to show success message
                setTimeout(function() {
                    // Redirect to QLE
                    let navEvt = $A.get("e.force:navigateToURL");
                    navEvt.setParams({
                        "url": "/apex/SBQQ__SB?scontrolCaching=1&id=" + component.get("v.recordId") + "&processed=true"
                    });
                    navEvt.fire();
                }, 1500);
                
            } else {
                // Handle error case
                component.set("v.isLoading", false);
                component.set("v.currentMessage", "Error updating quote lines. Please try again.");
                console.error("Error updating quote lines: ", response.getError());
                
                // Show error toast
                let toastEvent = $A.get("e.force:showToast");
                toastEvent.setParams({
                    "title": "Error",
                    "message": "Failed to update quote line discounts: " + response.getError()[0].message,
                    "type": "error",
                    "mode": "sticky"
                });
                toastEvent.fire();
                
                // Redirect back after error
                setTimeout(function() {
                    let navEvt = $A.get("e.force:navigateToURL");
                    navEvt.setParams({
                        "url": "/" + component.get("v.recordId")
                    });
                    navEvt.fire();
                }, 3000);
            }
        });
        
        $A.enqueueAction(updateAction);
    }
})