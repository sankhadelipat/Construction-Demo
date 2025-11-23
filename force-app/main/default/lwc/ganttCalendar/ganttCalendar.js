import { LightningElement, api } from 'lwc';
import assignWorkerToJob from '@salesforce/apex/JobSchedulerController.assignWorkerToJob';
import isWorkerAvailable from '@salesforce/apex/JobController.isWorkerAvailable';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class GanttCalendar extends LightningElement {
    @api jobId;

    _assignments = [];
    months = [];

    @api
    set assignments(value) {
        this._assignments = value || [];
        try {
            this.generateCalendar();
        } catch (e) {
            console.error('Calendar generation failed:', e);
        }
    }

    get assignments() {
        return this._assignments;
    }

    connectedCallback() {
        try {
            this.generateCalendar();
        } catch (e) {
            console.error('Calendar init failed:', e);
        }
    }

    generateCalendar() {
        const today = new Date();
        const months = [];

        for (let m = 0; m < 3; m++) {
            const monthDate = new Date(today.getFullYear(), today.getMonth() + m, 1);
            const monthLabel = monthDate.toLocaleString('default', { month: 'long', year: 'numeric' });

            const days = [];
            const totalDays = new Date(monthDate.getFullYear(), monthDate.getMonth() + 1, 0).getDate();

            for (let d = 1; d <= totalDays; d++) {
                const date = new Date(monthDate.getFullYear(), monthDate.getMonth(), d);
                const isoDate = date.getFullYear() + '-' +
                    String(date.getMonth() + 1).padStart(2, '0') + '-' +
                    String(date.getDate()).padStart(2, '0');

                const isWeekend = date.getDay() === 0 || date.getDay() === 6;

                const dayAssignments = this._assignments
                    .filter(a =>
                        a.Start_Date__c && a.End_Date__c &&
                        a.Start_Date__c <= isoDate && a.End_Date__c >= isoDate
                    )
                    .map(a => ({
                        ...a,
                        cssClass: a.In_Leave__c ? 'assignment-box leave' : 'assignment-box active'
                    }));

                const cellClass = isWeekend ? 'day-cell weekend' : 'day-cell';

                days.push({
                    label: d,
                    iso: isoDate,
                    isWeekend,
                    cellClass,
                    assignments: dayAssignments
                });
            }

            months.push({ label: monthLabel, days });
        }

        this.months = months;
    }

    handleDragOver(event) {
        event.preventDefault();
    }

    async handleDrop(event) {
        event.preventDefault();

        const source = event.dataTransfer.getData('source');
        const labourId = event.dataTransfer.getData('labourId');
        const dropDate = event.currentTarget.dataset.date;

        if (source === 'workerList') {
            try {
                const isAvailable = await isWorkerAvailable({
                    jobId: this.jobId,
                    labourId,
                    startDate: dropDate,
                    endDate: dropDate
                });

                if (!isAvailable) {
                    this.dispatchEvent(
                        new ShowToastEvent({
                            title: 'Assignment Conflict',
                            message: 'This worker is already assigned on ' + dropDate,
                            variant: 'warning',
                            mode: 'dismissable'
                        })
                    );
                    return;
                }

                this.dispatchEvent(new CustomEvent('startworkerassignment', {
                    detail: { labourId, dropDate }
                }));

            } catch (error) {
                console.error('Conflict check failed:', error);
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error',
                        message: error.body?.message || error.message,
                        variant: 'error'
                    })
                );
            }
        }
    }

    handleAssignmentDragStart(event) {
        const assignmentId = event.target.dataset.assignmentId;
        event.dataTransfer.setData('assignmentId', assignmentId);
        event.dataTransfer.setData('source', 'calendar');

        this.dispatchEvent(new CustomEvent('assignmentdragstart', {
            detail: { assignmentId },
            bubbles: true,
            composed: true
        }));
    }
}