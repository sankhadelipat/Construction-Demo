import { LightningElement, track, wire } from 'lwc';
import getProjectPhases from '@salesforce/apex/JobGanttChartController.getProjectPhases';

export default class JobGanttChart extends LightningElement {
    @track months = [];
    @track weeks = [];
    @track groupedProjects = [];
    @track tooltip = {
        visible: false,
        text: '',
        style: ''
    };

    @track showSchedulerModal = false;
    @track selectedJobId = '';
    @track selectedStartDate = '';
    @track selectedEndDate = '';
    @track selectedPhaseName = '';

    connectedCallback() {
        this.generateMonths();
    }

    generateMonths() {
        const today = new Date();
        const monthLabels = [];
        const weekLabels = [];

        for (let i = 0; i < 10; i++) {
            const monthDate = new Date(today.getFullYear(), today.getMonth() + i, 1);
            const label = monthDate.toLocaleString('default', { month: 'short', year: 'numeric' });
            monthLabels.push({ label });

            // Push 4 weeks per month: W1, W2, W3, W4
            for (let w = 1; w <= 4; w++) {
                weekLabels.push({
                    key: `${label}-W${w}`,
                    label: `W${w}`
                });
            }
        }

        this.months = monthLabels;
        this.weeks = weekLabels;
    }

    @wire(getProjectPhases)
    wiredProjects({ error, data }) {
        if (data) {
            const today = new Date();
            const groupedMap = {};

            data.forEach(row => {
                const projectName = row.projectName;
                const startDate = new Date(row.startDate);
                const endDate = new Date(row.endDate);
                const key = `${projectName}-${row.phase}`;
                const timelineCells = [];

                for (let i = 0; i < 10; i++) {
                    const monthStart = new Date(today.getFullYear(), today.getMonth() + i, 1);
                    const monthEnd = new Date(monthStart.getFullYear(), monthStart.getMonth() + 1, 0);
                    const visible = startDate <= monthEnd && endDate >= monthStart;

                    if (visible) {
                        const barStart = startDate > monthStart ? startDate : monthStart;
                        const barEnd = endDate < monthEnd ? endDate : monthEnd;

                        const daysInMonth = (monthEnd - monthStart) / (1000 * 60 * 60 * 24) + 1;
                        const barDuration = (barEnd - barStart) / (1000 * 60 * 60 * 24) + 1;
                        const offset = ((barStart - monthStart) / (1000 * 60 * 60 * 24)) / daysInMonth * 100;
                        const width = (barDuration / daysInMonth) * 100;

                        let barColor = '#4CAF50';
                        if (barDuration > 30) {
                            barColor = '#5907c8';
                        } else if (barDuration > 15) {
                            barColor = '#0ac8d1';
                        }

                        const barStyle = `position: absolute; left: ${offset}%; width: ${width}%; background-color: ${barColor}; height: 20px; border-radius: 4px; cursor: pointer;`;
                        let tooltip = `Start: ${barStart.toDateString()} | End: ${barEnd.toDateString()}\nLabours:`;

                        if (Array.isArray(row.labours) && row.labours.length > 0) {
                            row.labours.forEach(labour => {
                                tooltip += `\n${labour.name} : Start: ${labour.start} | End: ${labour.end}`;
                            });
                        } else {
                            tooltip += `\nNone`;
                        }

                        timelineCells.push({
                            key: `${key}-${i}`,
                            visible: true,
                            barStyle,
                            tooltip,
                            barStart: barStart.toISOString().split('T')[0],
                            barEnd: barEnd.toISOString().split('T')[0],
                            projectId: row.id || row.Id
                        });
                    } else {
                        timelineCells.push({
                            key: `${key}-${i}`,
                            visible: false,
                            barStyle: '',
                            tooltip: ''
                        });
                    }
                }

                if (!groupedMap[projectName]) {
                    groupedMap[projectName] = [];
                }

                groupedMap[projectName].push({
                    key,
                    phase: row.phase,
                    timelineCells
                });
            });

            this.groupedProjects = Object.keys(groupedMap).map(projectName => ({
                projectName,
                phases: groupedMap[projectName],
                isExpanded: false,
                arrow: '▶'
            }));
        } else {
            console.error('Error fetching data:', error);
        }
    }

    handleMouseOver(event) {
        const text = event.target.dataset.tooltip;
        this.tooltip = {
            visible: true,
            text,
            style: `position:fixed; top:${event.clientY + 12}px; left:${event.clientX + 12}px;`
        };
    }

    handleMouseMove(event) {
        this.tooltip = {
            ...this.tooltip,
            style: `position:fixed; top:${event.clientY + 12}px; left:${event.clientX + 12}px;`
        };
    }

    handleMouseOut() {
        this.tooltip.visible = false;
    }

    handleBarClick(event) {
        this.selectedJobId = event.target.dataset.recordId;
        this.selectedStartDate = event.target.dataset.start;
        this.selectedEndDate = event.target.dataset.end;
        this.selectedPhaseName = event.target.dataset.phaseName;
        this.showSchedulerModal = true;
    }

    handleSchedulerClose() {
        this.showSchedulerModal = false;
        this.selectedJobId = '';
        this.selectedStartDate = '';
        this.selectedEndDate = '';
        this.selectedPhaseName = '';
    }

    handleSchedulerConfirm(event) {
        const { recordId, startDate, endDate, phase } = event.detail;
        console.log('Confirmed scheduling:', { recordId, startDate, endDate, phase });
        // Place Apex call here to save Job_Assignment__c records
    }

    handleRemoveWorker(event) {
        const { workerId, workerName } = event.detail;
        console.log('Remove worker:', workerId, workerName);
        // Trigger removeWorkerModal from here
    }

    toggleExpand(event) {
        const projectName = event.currentTarget.dataset.projectName;
        this.groupedProjects = this.groupedProjects.map(project => {
            if (project.projectName === projectName) {
                const newExpanded = !project.isExpanded;
                return {
                    ...project,
                    isExpanded: newExpanded,
                    arrow: newExpanded ? '▼' : '▶'
                };
            }
            return project;
        });
    }
}