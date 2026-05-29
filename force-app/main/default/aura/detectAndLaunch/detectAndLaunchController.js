({
    doInit: function(component, event, helper) {
        console.log('doInit fired!');
        
        var tempFieldList = ['Id'];
        if (component.get("v.fieldChange")) {
            tempFieldList.push(component.get("v.fieldChange"));
            component.set("v.fieldCompare", component.get("v.fieldChange"));
        }
        component.set("v.fieldNameList", tempFieldList);
        
        helper.checkFields(component);
    },
    
    openModal: function(component, event, helper) {
        component.set('v.openModal', true);
        console.log("Calling handleFlow...");
        helper.handleFlow(component, event, helper);
    },
    
    closeModal: function(component, event, helper) {
        var recordId = component.get("v.recordId");
         console.log('Record ID:', recordId);
        component.set('v.openModal', false);
        var action = component.get("c.revertOpportunityStage");
        action.setParams({
        "opportunityId": recordId,
    });
         action.setCallback(this, function(response) {
        var state = response.getState();
        if (state === "SUCCESS") {
            console.log('Opportunity updated successfully');
            window.location.reload();
        } else {
            console.error('Error updating opportunity:', response.getError());
        }
    });

    $A.enqueueAction(action);
    console.log('Modal Closed');
    },
    
    flowStatusChange: function(component, event, helper) {
        console.log("Flow status change event fired!");
        if (event.getParam("status") === "FINISHED") {
            component.set('v.openModal', false);
            window.location.reload();
            // Get the flow output values
          
        } else if (status === "CANCELLED") { 
            component.set("v.openModal", true);
        }
    },
    
    recordUpdated: function(component, event, helper) {
        var eventParams = event.getParams();
        
        if (eventParams.changeType === "CHANGED") {
            console.log('Changed fields: ', JSON.stringify(eventParams.changedFields));
        }
        
        // First check if we've already checked the fields
        if (!component.get("v.fieldsChecked")) {
            helper.checkFields(component, function() {
                // After fields are checked, process the event
                helper.processRecordUpdate(component, eventParams);
            });
        } else {
            helper.processRecordUpdate(component, eventParams);
        }
    },
})