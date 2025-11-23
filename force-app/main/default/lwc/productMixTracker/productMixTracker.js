import { LightningElement, track } from 'lwc';
import getMaterialUsageByQuoteStatus from '@salesforce/apex/ProductMixTrackerController.getMaterialUsageByQuoteStatus';
import ChartJS from '@salesforce/resourceUrl/ChartJS';
import { loadScript } from 'lightning/platformResourceLoader';

export default class ProductMixTracker extends LightningElement {
    chartJsInitialized = false;
    charts = {};
    data = {};
    tableStatusFilter = 'all';
    categories = ['Draft', 'In Review', 'Accepted'];
    profitGain = null;

    // ✅ New date range fields (initialized to current month → today)
    //selectedStartDate = this.getMonthStart();
    //selectedEndDate = this.getToday();
    @track selectedStartDate;
    @track selectedEndDate;

    materialColorMap = {
        'Stainless': '#1E88E5',
        'Unicote': '#F4511E',
        'Zinc': '#43A047',
        'Copper': '#FB8C00',
        'Aluminium': '#00ACC1',
        'Colorbond': '#8E24AA'
    };

    connectedCallback() {
        // ✅ Ensure default values are in YYYY-MM-DD
        let today = new Date();
        let start = new Date(today);
        start.setDate(start.getDate() - 30); // last 30 days by default

        this.selectedStartDate = this.formatDate(start);
        this.selectedEndDate = this.formatDate(today);

        console.log('👉 Default Start Date =', this.selectedStartDate);
        console.log('👉 Default End Date =', this.selectedEndDate);

        this.fetchData();
    }

    formatDate(dateObj) {
        const year = dateObj.getFullYear();
        const month = String(dateObj.getMonth() + 1).padStart(2, '0');
        const day = String(dateObj.getDate()).padStart(2, '0');
        return `${year}-${month}-${day}`; // ✅ YYYY-MM-DD
    }

    formatDisplayDate(dateStr) {
        if (!dateStr) return '';
        const options = { year: 'numeric', month: 'short', day: 'numeric' };
        return new Date(dateStr).toLocaleDateString('en-GB', options);
    }

    get displayRange() {
        return this.selectedStartDate && this.selectedEndDate
            ? `${this.formatDisplayDate(this.selectedStartDate)} → ${this.formatDisplayDate(this.selectedEndDate)}`
            : '';
    }

    handleStartDateChange(event) {
        this.selectedStartDate = event.target.value;
        console.log('📅 Start Date picked:', this.selectedStartDate);
        this.fetchData();
    }

    handleEndDateChange(event) {
        this.selectedEndDate = event.target.value;
        console.log('📅 End Date picked:', this.selectedEndDate);
        this.fetchData();
    }

    handleTableStatusFilterChange(event) {
        this.tableStatusFilter = event.target.value;
        console.log('📊 Table filter changed →', this.tableStatusFilter);
    }

    fetchData() {
        console.log('📡 Calling Apex with range:', this.selectedStartDate, '→', this.selectedEndDate);
        getMaterialUsageByQuoteStatus({
            startDate: this.selectedStartDate,
            endDate: this.selectedEndDate
        })
            .then(result => {
                console.log('✅ Apex result:', JSON.parse(JSON.stringify(result)));
                this.data = result.data || {};
                this.profitGain = result.profitGain || null;
                if (this.chartJsInitialized) {
                    this.renderCharts();
                }
            })
            .catch(err => {
                console.error('Apex error:', err);
            });
    }

    renderedCallback() {
        if (this.chartJsInitialized) return;
        loadScript(this, ChartJS)
            .then(() => {
                this.chartJsInitialized = true;
                console.log('📦 Chart.js loaded');
                this.renderCharts();
            })
            .catch(err => {
                console.error('Chart.js load error:', err);
            });
    }

    renderCharts() {
        setTimeout(() => {
            this.categories.forEach(status => {
                const canvas = this.template.querySelector(`canvas[data-category="${status}"]`);
                if (!canvas) return;

                const rawData = this.data[status];
                if (!rawData || Object.keys(rawData).length === 0) return;

                const labels = Object.keys(rawData).sort();
                const values = labels.map(label => rawData[label]);
                const total = values.reduce((a, b) => a + b, 0);
                const colors = labels.map(label => this.materialColorMap[label] || '#CCCCCC');

                const ctx = canvas.getContext('2d');
                if (this.charts[status]) {
                    this.charts[status].destroy();
                }

                this.charts[status] = new window.Chart(ctx, {
                    type: 'doughnut',
                    data: {
                        labels,
                        datasets: [{
                            data: values,
                            backgroundColor: colors
                        }]
                    },
                    options: {
                        responsive: true,
                        animation: {
                            animateScale: true,
                            duration: 800
                        },
                        plugins: {
                            legend: { display: false },
                            tooltip: {
                                callbacks: {
                                    label: function (context) {
                                        let val = context.parsed;
                                        let percent = ((val / total) * 100).toFixed(1);
                                        return `${context.label}: ${val} (${percent}%)`;
                                    }
                                }
                            }
                        }
                    }
                });
            });
        }, 0);
    }

    get chartData() {
        return this.categories.map(status => {
            return {
                status,
                hasData: this.data[status] && Object.keys(this.data[status]).length > 0
            };
        });
    }

    get legendItems() {
        return Object.entries(this.materialColorMap).map(([label, color]) => {
            return { label, colorStyle: `background-color: ${color};` };
        });
    }

    get tableRows() {
        const materialSet = new Set();
        let statusesToUse = this.tableStatusFilter === 'all' ? this.categories : [this.tableStatusFilter];

        statusesToUse.forEach(status => {
            const materials = this.data[status];
            if (materials) {
                Object.keys(materials).forEach(m => materialSet.add(m));
            }
        });

        const materials = Array.from(materialSet).sort();
        let grandTotal = 0;
        materials.forEach(material => {
            statusesToUse.forEach(status => {
                grandTotal += this.data[status]?.[material] || 0;
            });
        });

        return materials.map(material => {
            const Draft = statusesToUse.includes('Draft') ? (this.data.Draft?.[material] || 0) : '-';
            const In_Review = statusesToUse.includes('In Review') ? (this.data['In Review']?.[material] || 0) : '-';
            const Accepted = statusesToUse.includes('Accepted') ? (this.data.Accepted?.[material] || 0) : '-';

            const total = statusesToUse.reduce((sum, status) => {
                return sum + (this.data[status]?.[material] || 0);
            }, 0);

            const percentage = grandTotal > 0 ? ((total / grandTotal) * 100).toFixed(1) + '%' : '0%';

            return { material, Draft, In_Review, Accepted, total, percentage };
        });
    }

    get imbalanceWarning() {
        const materialTotals = {};
        let grandTotal = 0;

        this.categories.forEach(status => {
            const materials = this.data[status];
            if (materials) {
                Object.keys(materials).forEach(material => {
                    if (!materialTotals[material]) materialTotals[material] = 0;
                    materialTotals[material] += materials[material];
                    grandTotal += materials[material];
                });
            }
        });

        const colorbondCount = materialTotals['Colorbond'] || 0;
        const colorbondPercent = (colorbondCount / grandTotal) * 100;

        if (colorbondPercent > 60) {
            const targetPerMaterial = Math.ceil(grandTotal / 3);
            const zincShortfall = Math.max(0, targetPerMaterial - (materialTotals['Zinc'] || 0));
            const copperShortfall = Math.max(0, targetPerMaterial - (materialTotals['Copper'] || 0));

            return {
                show: true,
                colorbondPercent: colorbondPercent.toFixed(1),
                zincTarget: zincShortfall,
                copperTarget: copperShortfall
            };
        }
        return { show: false };
    }
}