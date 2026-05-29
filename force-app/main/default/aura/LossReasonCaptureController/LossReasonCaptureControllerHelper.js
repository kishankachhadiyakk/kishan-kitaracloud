({
checkStage: function(component, callback) {
var recordId = component.get("v.recordId");
if (recordId) {
var action = component.get("c.checkIfClosedLostStage");
action.setParams({
"recordId": recordId
});
        action.setCallback(this, function(response) {
            var state = response.getState();
            if (state === "SUCCESS") {
                var isClosedLostStage = response.getReturnValue();
                console.log('checkIfClosedLostStage result: ' + isClosedLostStage);
                
                component.set("v.isClosedLostStage", isClosedLostStage);
                
                // If stage is "Closed Lost" and modal is not open, open it
                if (isClosedLostStage && !component.get("v.openModal")) {
                    component.set("v.openModal", true);
                }
            } else {
                var errors = response.getError();
                console.error('Error checking stage:', 
                             errors && errors[0] ? errors[0].message : 'Unknown error');
            }
            
            // Mark fields as checked
            component.set("v.isFieldsChecked", true);
            
            // Call callback if provided
            if (callback) {
                callback();
            }
        });
        
        $A.enqueueAction(action);
    } else {
        component.set("v.isFieldsChecked", true);
        if (callback) {
            callback();
        }
    }
},

processRecordUpdate: function(component, eventParams) {
    var isClosedLostStage = component.get("v.isClosedLostStage");
    
    // If stage is "Closed Lost" and modal is not open, open it
    if (isClosedLostStage && !component.get("v.openModal")) {
        component.set("v.openModal", true);
    }
    
    // When record is changed, check if StageName is changed to "Closed Lost"
    if (eventParams.changeType === "CHANGED") {
        var changedFields = eventParams.changedFields;
        if (changedFields.StageName && changedFields.StageName.value === 'Closed Lost' && changedFields.Loss_Reason__c && changedFields.Loss_Reason__c.value != 'Duplicate Opportunity' && changedFields.Loss_Reason__c.value != 'Inherited From Previous AE - No Notes') {
            if (!component.get("v.openModal")) {
                component.set("v.openModal", true);
            }
        }
    }
}
})