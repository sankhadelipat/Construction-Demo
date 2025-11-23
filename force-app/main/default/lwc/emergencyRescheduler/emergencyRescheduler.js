import { LightningElement, track } from 'lwc';
import getAllLabours from '@salesforce/apex/JobSchedulerController.getAllWorkers';
import rescheduleLabourAssignments from '@salesforce/apex/JobSchedulerController.rescheduleLabourAssignments';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class EmergencyRescheduler extends LightningElement {
    @track isModalOpen = false;
    @track labourOptions = [];
    @track reason;
    selectedLabour;
    fromDate;
    toDate;

    connectedCallback() {
        getAllLabours().then(result => {
            this.labourOptions = result.map(l => ({
                label: l.Name,
                value: l.Id
            }));
        }).catch(error => {
            this.showToast('Error', 'Failed to load labours', 'error');
            console.error(error);
        });
    }

    openModal() {
        this.isModalOpen = true;
    }

    closeModal() {
        this.isModalOpen = false;
        this.selectedLabour = null;
        this.fromDate = null;
        this.toDate = null;
        this.reason = null;
    }

    handleLabourChange(event) {
        this.selectedLabour = event.detail.value;
    }

    handleFromDate(event) {
        this.fromDate = event.target.value;
    }

    handleToDate(event) {
        this.toDate = event.target.value;
    }

    handleReschedule() {
        if (!this.selectedLabour || !this.fromDate || !this.toDate || !this.reason) {
            this.showToast('Warning', 'Please fill all fields', 'warning');
            return;
        }

        rescheduleLabourAssignments({
            labourId: this.selectedLabour,
            fromDate: this.fromDate,
            toDate: this.toDate,
            reason: this.reason
        }).then(() => {
            this.showToast('Success', 'Assignments rescheduled successfully', 'success');
            this.closeModal();
        }).catch(error => {
            this.showToast('Error', 'Failed to reschedule assignments', 'error');
            console.error(error);
        });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    handleReason(event) {
        this.reason = event.target.value;
    }
}