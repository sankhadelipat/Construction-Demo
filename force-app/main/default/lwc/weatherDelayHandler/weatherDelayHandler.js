import { LightningElement, track, wire } from 'lwc';
import delayAssignments from '@salesforce/apex/WeatherDelayController.delayAssignments';
import getStates from '@salesforce/apex/WeatherDelayController.getStates';

export default class WeatherDelayHandler extends LightningElement {
    @track selectedState = '';
    @track selectedWeather = '';
    @track selectedDays = '';
    @track showSuccess = false;

    @track stateOptions = [];

    weatherOptions = [
        { label: 'Storm', value: 'Storm' },
        { label: 'Rain', value: 'Rain' },
        { label: 'Heatwave', value: 'Heatwave' },
        { label: 'Flood', value: 'Flood' }
    ];

    daysOptions = Array.from({ length: 10 }, (_, i) => ({
        label: `${i + 1}`, value: `${i + 1}`
    }));

    @wire(getStates)
    wiredStates({ error, data }) {
        if (data) {
            this.stateOptions = data.map(state => ({
                label: state, value: state
            }));
        } else if (error) {
            console.error('Error loading states:', error);
        }
    }

    handleStateChange(event) {
        this.selectedState = event.detail.value;
    }

    handleWeatherChange(event) {
        this.selectedWeather = event.detail.value;
    }

    handleDaysChange(event) {
        this.selectedDays = event.detail.value;
    }

    async handleConfirm() {
        if (!this.selectedWeather || !this.selectedDays || !this.selectedState) return;

        try {
            await delayAssignments({
                weather: this.selectedWeather,
                daysToDelay: parseInt(this.selectedDays, 10),
                state: this.selectedState
            });

            this.showSuccess = true;

            setTimeout(() => {
                window.location.reload();
            }, 1000);
        } catch (error) {
            console.error('Error delaying assignments:', error);
        }
    }
}