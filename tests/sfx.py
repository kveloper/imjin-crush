"""Render short, non-musical impact, glass, wind and metal sound effects."""
import wave
import numpy as np
from pathlib import Path

rate = 32000
rng = np.random.default_rng(1327)
t = np.arange(rate * 2) / rate
tau = np.pi*2
noise=rng.normal(0,1,len(t))
def low(n):
    return np.convolve(noise,np.ones(n)/np.sqrt(n),'same')
def tone(f,d=0):
    return np.sin(tau*(f*t + d*t*t))
def tail(x):
    return np.exp(-x*t)
def metal(f):
    return sum(tone(f*k)*tail(k*6)/k for k in [1,1.47,2.93,4.19])
def thump(f):
    return np.sin(tau*(f*t+3*(1-tail(42))))*tail(8)
def wind(center,width,n):
    return low(n)*np.exp(-((t-center)/width)**2)
def save(name,duration,signal,level=0.85):
    data=signal[:int(duration*rate)]
    data=data*np.minimum(1,t[:len(data)]*650)*np.clip((duration-t[:len(data)])*20,0,1)
    data=np.tanh(2*data/np.max(np.abs(data)))*32767*level
    with wave.open(str(Path('audio')/(name+'.wav')),'wb') as out:
        out.setparams((1,2,rate,0,'NONE','NONE'))
        out.writeframes(data.astype('<i2').tobytes())
save('tap',.14,thump(240)*tail(27)+metal(1240)*tail(25),.48)
save('move',.18,wind(.064,.035,8)+tone(410,1520)*tail(22),.45)
save('miss',.23,tone(230,-300)*tail(11)+low(43)*tail(14),.5)
save('blade',.61,wind(.045,.04,3)*1.4+metal(1090)+metal(1647)*.42+thump(122))
save('gun',.84,(low(59)+.4*low(10)+.25*noise*tail(21))*tail(5)+thump(52)*1.4)
save('heal',.68,tone(850,820)*tail(6)+.4*metal(1688)+.12*wind(.15,.12,2),.42)
save('rage',.55,wind(.12,.09,24)+tone(140,580)*tail(6)+.18*metal(725),.62)
save('smash',1.1,thump(44)*2+low(90)*tail(4)+noise*tail(18)+.3*metal(420))
save('power',.9,metal(885)+metal(1120)+thump(68)+wind(.2,.14,5)*.4,.61)
save('win',1.35,metal(590)+.8*metal(1175)+low(75)*tail(3)*.4+thump(94)+wind(.37,.18,8)*.28)
save('lose',1.12,thump(58)+.38*low(76)*tail(3)+tone(146,-49)*tail(3),.62)
