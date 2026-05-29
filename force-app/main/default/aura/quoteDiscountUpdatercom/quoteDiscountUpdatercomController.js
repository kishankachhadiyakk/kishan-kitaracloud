// QuoteDiscountUpdaterController.js
({
    doInit : function(component, event, helper) {
        // Set initial message
        component.set("v.currentMessage", "Initializing discount update...");
        
        // get recordId from URL
        var pageRef = component.get("v.pageReference");
        if (pageRef && pageRef.state && pageRef.state.c__recordId) {
            component.set("v.recordId", pageRef.state.c__recordId);
        }
        
        // Add a small delay to show the initial message
        setTimeout(function() {
            helper.updateQuoteDiscounts(component);
        }, 500);
    }
})