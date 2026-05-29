({
doInit: function(component, event, helper) {
console.log('LossReasonCapture: doInit fired!');
helper.checkStage(component);
},
recordUpdated: function(component, event, helper) {
    var eventParams = event.getParams();

    if (eventParams.changeType === "CHANGED") {
        var record = component.get("v.opportunityRecord");
        var stageValue = record.StageName;

        console.log('Stage:', stageValue);

        if (stageValue === 'Closed Lost') {
            // Call Apex method to verify if modal should be shown
            var action = component.get("c.checkIfClosedLostStage");
            action.setParams({
                recordId: component.get("v.recordId")
            });

            action.setCallback(this, function(response) {
                var state = response.getState();
                if (state === "SUCCESS") {
                    var shouldShowModal = response.getReturnValue();
                    console.log('Should show modal:', shouldShowModal);

                    if (shouldShowModal && !component.get("v.openModal")) {
                        component.set("v.openModal", true);
                    }
                } else {
                    console.error('Error calling checkIfClosedLostStage:', response.getError());
                }
            });

            $A.enqueueAction(action);
        }
    }

    if (!component.get("v.isFieldsChecked")) {
        helper.checkStage(component, function() {
            helper.processRecordUpdate(component, eventParams);
        });
    } else {
        helper.processRecordUpdate(component, eventParams);
    }
},

closeModal: function(component, event, helper) {
    console.log('Closing modal and reverting stage');
    
    component.set('v.isLoading', true);
    
    // Revert opportunity stage to previous stage
    var recordId = component.get("v.recordId");
    console.log('Record ID:', recordId);
    
    var action = component.get("c.revertOpportunityStage");
    action.setParams({
        "opportunityId": recordId
    });
    
    action.setCallback(this, function(response) {
        
        var state = response.getState();
        if (state === "SUCCESS") {
            component.set('v.openModal', false);
            console.log('Opportunity stage reverted successfully');
            // Refresh the page to show updated stage
                window.location.reload();
        } else {
            console.error('Error reverting opportunity stage:', response.getError());
        }
    });
    
    $A.enqueueAction(action);
},

saveLossReason: function(component, event, helper) {
    console.log('Saving loss reason details');
    
    var lossReasonDetails = component.get("v.lossReasonDetails");
    var recordId = component.get("v.recordId");
    
    // Validate input
    if (!lossReasonDetails || lossReasonDetails.trim() === '') {
        // Show error message
        var toastEvent = $A.get("e.force:showToast");
        if (toastEvent) {
            toastEvent.setParams({
                title: "Error",
                message: "Please provide loss reason details before saving.",
                type: "error"
            });
            toastEvent.fire();
        } else {
            // Fallback if toast event not available
            alert("Please provide loss reason details before saving.");
        }
        return;
    }
    
    // Save loss reason details to opportunity
    var action = component.get("c.updateLossReasonDetails");
    action.setParams({
        "opportunityId": recordId,
        "lossReasonDetails": lossReasonDetails
    });
    
    action.setCallback(this, function(response) {
        var state = response.getState();
        if (state === "SUCCESS") {
            console.log('Loss reason details saved successfully');
            component.set('v.openModal', false);
            
            // Show success message
            var toastEvent = $A.get("e.force:showToast");
            if (toastEvent) {
                toastEvent.setParams({
                    title: "Success",
                    message: "Loss reason details saved successfully.",
                    type: "success"
                });
                toastEvent.fire();
            }
            
            // Refresh the page to show updated loss reason
            window.location.reload();
        } else {
            console.error('Error saving loss reason details:', response.getError());
            
            // Show error message
            var toastEvent = $A.get("e.force:showToast");
            if (toastEvent) {
                toastEvent.setParams({
                    title: "Error",
                    message: "Failed to save loss reason details. Please try again.",
                    type: "error"
                });
                toastEvent.fire();
            }
        }
    });
    
    $A.enqueueAction(action);
}
})