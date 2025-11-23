import { LightningElement, track } from 'lwc';
import getAllJobs from '@salesforce/apex/JobController.getAllJobs';
import getJobPhaseData from '@salesforce/apex/JobController.getJobPhaseData';
import updateJobPhaseDates from '@salesforce/apex/JobController.updateJobPhaseDates';
import getAllWorkers from '@salesforce/apex/JobController.getAllWorkers';
import getAssignmentsForPhase from '@salesforce/apex/JobController.getAssignmentsForPhase';
import createJobAssignment from '@salesforce/apex/JobController.createJobAssignment';
import removeJobAssignment from '@salesforce/apex/JobController.removeJobAssignment';
import getJobProjection from '@salesforce/apex/JobProjectionController.getJobProjection';
import isWorkerAvailable from '@salesforce/apex/JobController.isWorkerAvailable';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class JobPhaseManager extends LightningElement {
    @track jobOptions = [];
    @track phaseOptions = [];
    @track selectedJobId = '';
    @track selectedPhase = '';
    @track startDate = '';
    @track endDate = '';
    @track showPhasePicklist = false;
    @track workers = [];
    @track assignments = [];
    @track showCalendar = false;
    @track projectionData;
    @track projectionError;

    // new modal state
    @track showAssignModal = false;
    currentLabourId = null;
    currentDropDate = null;

    connectedCallback() {
        getAllJobs().then(data => {
            this.jobOptions = data.map(job => ({
                label: job.Name,
                value: job.Id
            }));
        });

        getAllWorkers().then(data => {
            this.workers = data;
        });
    }

    formatDateToISO(dateString) {
        if (!dateString) return '';
        return dateString.split('T')[0];
    }

    formatDateToDisplay(dateString) {
        if (!dateString) return '';
        const dateObj = new Date(dateString);
        return dateObj.toLocaleDateString('en-GB', {
            day: '2-digit',
            month: 'short',
            year: 'numeric'
        });
    }

    handleJobChange(event) {
        this.selectedJobId = event.detail.value;
        this.selectedPhase = '';
        this.startDate = '';
        this.endDate = '';
        this.showPhasePicklist = false;
        this.assignments = [];

        getJobPhaseData({ jobId: this.selectedJobId, phaseNumber: 1 })
            .then(data => {
                const totalPhases = parseInt(data.noOfPhases, 10);
                this.phaseOptions = Array.from({ length: totalPhases }, (_, i) => ({
                    label: `Phase ${i + 1}`,
                    value: (i + 1).toString()
                }));
                this.showPhasePicklist = true;
            });
    }

    handlePhaseChange(event) {
        this.selectedPhase = event.detail.value;
        getJobPhaseData({ jobId: this.selectedJobId, phaseNumber: parseInt(this.selectedPhase) })
            .then(data => {
                this.startDate = this.formatDateToISO(data.startDate);
                this.endDate = this.formatDateToISO(data.endDate);
                return getAssignmentsForPhase({
                    jobId: this.selectedJobId,
                    phaseNumber: parseInt(this.selectedPhase)
                });
            })
            .then(data => {
                this.assignments = data;
            });

        getJobProjection({ jobId: this.selectedJobId })
            .then(data => {
                this.projectionData = data;
                this.projectionError = null;
            })
            .catch(error => {
                this.projectionData = null;
                this.projectionError = error.body?.message || error.message;
            });
    }

    handleStartDateChange(event) {
        this.startDate = event.detail.value;
    }

    handleEndDateChange(event) {
        this.endDate = event.detail.value;
    }

    handleSave() {
        updateJobPhaseDates({
            jobId: this.selectedJobId,
            phaseNumber: parseInt(this.selectedPhase),
            startDate: this.startDate,
            endDate: this.endDate
        })
        .then(() => {
            return getAssignmentsForPhase({
                jobId: this.selectedJobId,
                phaseNumber: parseInt(this.selectedPhase)
            });
        })
        .then(assignments => {
            this.assignments = JSON.parse(JSON.stringify(assignments));
        })
        .catch(error => {
            console.error('Error saving phase dates:', error);
        });
    }

    handleDragStart(event) {
        event.dataTransfer.setData("labourId", event.target.dataset.id);
        event.dataTransfer.setData("source", "workerList");
    }

    // Instead of prompt(), open modal
    handleAssignWorker(event) {
        this.currentLabourId = event.detail.labourId;
        this.currentDropDate = event.detail.dropDate;
        this.startDate = this.currentDropDate;
        this.endDate = this.currentDropDate;
        this.showAssignModal = true;
    }

    async handleAssignConfirm() {
        if (!this.startDate || !this.endDate || !this.currentLabourId) return;

        try {
            const start = new Date(this.startDate);
            const end = new Date(this.endDate);
            const isSingleDay = this.startDate === this.endDate;

            const createPromises = [];
            const conflicts = [];

            let current = new Date(start);
            while (current <= end) {
                const day = current.getDay();
                const isoDate = current.toISOString().split('T')[0];

                if (isSingleDay || (day !== 0 && day !== 6)) {
                    createPromises.push(
                        isWorkerAvailable({
                            jobId: this.selectedJobId,
                            labourId: this.currentLabourId,
                            startDate: isoDate,
                            endDate: isoDate
                        }).then(isAvailable => {
                            if (isAvailable) {
                                return createJobAssignment({
                                    jobId: this.selectedJobId,
                                    phaseNumber: parseInt(this.selectedPhase),
                                    labourId: this.currentLabourId,
                                    startDate: isoDate,
                                    endDate: isoDate
                                });
                            } else {
                                conflicts.push(this.formatDateToDisplay(isoDate));
                                return null;
                            }
                        })
                    );
                }
                current.setDate(current.getDate() + 1);
            }

            await Promise.all(createPromises);

            if (conflicts.length > 0) {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Assignment Conflict',
                    message: `Worker already assigned on: ${conflicts.join(', ')}`,
                    variant: 'warning'
                }));
            }

            this.closeAssignModal();

            const assignments = await getAssignmentsForPhase({
                jobId: this.selectedJobId,
                phaseNumber: parseInt(this.selectedPhase)
            });
            this.assignments = JSON.parse(JSON.stringify(assignments));
        } catch (error) {
            console.error('Assignment failed:', error);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: error.body?.message || error.message,
                variant: 'error'
            }));
        }
    }

    closeAssignModal() {
        this.showAssignModal = false;
        this.currentDropDate = null;
        this.currentLabourId = null;
        //this.startDate = '';
        //this.endDate = '';
    }

    handleDropToDelete(event) {
        event.preventDefault();
        const assignmentId = this._draggedAssignmentId;
        if (!assignmentId) return;

        removeJobAssignment({ assignmentId })
            .then(() => {
                return getAssignmentsForPhase({
                    jobId: this.selectedJobId,
                    phaseNumber: parseInt(this.selectedPhase)
                });
            })
            .then(assignments => {
                this.assignments = JSON.parse(JSON.stringify(assignments));
                this._draggedAssignmentId = null;
            })
            .catch(err => {
                console.error('Failed to remove assignment:', err);
            });
    }

    allowDrop(event) {
        event.preventDefault();
    }

    handleAssignmentDragStart(event) {
        const assignmentId = event.detail.assignmentId;
        this._draggedAssignmentId = assignmentId;
    }

    handleRefreshAssignments() {
        if (!this.selectedJobId || !this.selectedPhase) return;

        getAssignmentsForPhase({
            jobId: this.selectedJobId,
            phaseNumber: parseInt(this.selectedPhase)
        })
        .then(data => {
            this.assignments = [];
            setTimeout(() => {
                this.assignments = JSON.parse(JSON.stringify(data));
            }, 0);
        })
        .catch(error => {
            console.error('Failed to refresh assignments:', error);
        });
    }

    handleCancelCalendar() {
        this.startDate = '';
        this.endDate = '';
        this.selectedPhase = '';
        this.assignments = [];
    }
}