suppressPackageStartupMessages({library(mgcv);library(dlnm);library(pscl);library(splines)})
set.seed(261218)
options(warn=1)
dir.create("results",showWarnings=FALSE)
out=function(z,n) write.csv(z,file.path("results",paste0(n,".csv")),row.names=FALSE)
p=readRDS("results/baseline_panel.rds")
q=read.csv("code/R1_1037주_건과명.csv")
stopifnot(nrow(p)==1037,all(p$year==q$year),all(p$week==q$week),all(p$raw_cases==q$patients),sum(q$reports)==952,all((q$patients==0)==(q$reports==0)))
p$reports=q$reports;p$patients=q$patients;p$calendar=p$year*52+p$week;p$time_idx=seq_len(nrow(p))
rownames(p)=seq_len(nrow(p));p$phase=q$phase_2022W01
NORAIN=!file.exists("results/rain_weekly.csv")
if(!NORAIN){
rain=read.csv("results/rain_weekly.csv")
for(v in c('dry','recorded','monthly','half','proxy','unfiltered','blank')){
 ix=match(p$calendar-7,rain$year*52+rain$week)
 p[[v]]=rain[[v]][ix]
}
stopifnot(max(abs(p$dry-p$precipitation_lag7))<1e-6,max(abs(p$recorded-p$precipitation_condobs_lag7))<1e-6)
} else {
 # Station-level rainfall summaries are derived from processed station files that are not redistributed.
 # Without them, the recorded-value series comes from the v2.0.0 input panel and the other rainfall alternatives are skipped.
 message("results/rain_weekly.csv not found: rainfall alternatives proxy, half, monthly, unfiltered and adjustBlank are skipped")
 p$dry=p$precipitation_lag7;p$recorded=p$precipitation_condobs_lag7
}
cb=crossbasis(p$avg_temp,lag=8,argvar=list(fun="lin"),arglag=list(fun="integer"))
stopifnot(all(cb[9,]==p$avg_temp[9:1]))
ref=readLines('code/11_reviewer_analysis.R')
eval(parse(text=ref[grep('^hac<-',ref):grep('^contrast<-',ref)]))
bind=function(x)do.call(rbind,x)
D=H=F=A=E=Z=I=C=list()
peak=order(p$patients,decreasing=TRUE)[1:2]
summaryrow=function(a,nm) data.frame(group=nm,weeks=nrow(a),reports=sum(a$reports),patients=sum(a$patients),patients_per_report=sum(a$patients)/sum(a$reports),positive=sum(a$reports>0),mean_reports=mean(a$reports),sd_reports=sd(a$reports),max_reports=max(a$reports),peak_reports=paste(which(tapply(a$reports,a$week,mean)==max(tapply(a$reports,a$week,mean))),collapse="/"),peak_patients=which.max(tapply(a$patients,a$week,mean)))
out(bind(lapply(c('All','Pre','Post','early','middle','late'),function(i)summaryrow(p[i=='All'|p$phase==i|p$period==i,],i))),'descriptive')
annual=function(a,nm,y){
 a=subset(a,year!=2020); u=tapply(a$cases*exp(2i*pi*(a$week-1)/52),a$year,sum);stopifnot(all(Mod(u)>0))
 u=u/Mod(u);g=as.numeric(names(u))>2020
 diff=function(j)Arg(sum(u[j])*Conj(sum(u[-j])))
 b=diff(which(g));s=combn(seq_along(u),sum(g),diff)
 data.frame(outcome=y,omitted=nm,shift=b*52/(2*pi),allocations=length(s),p=mean(abs(s)>=abs(b)-1e-12))
}
for(y in c('patients','reports')){
 d=p;d$cases=d[[y]]
 for(a in c(0,2005,2021:2024))A[[length(A)+1]]=annual(d[d$year!=a,],a,y)
 A[[length(A)+1]]=annual(d[-peak,],'bothPeaks',y)
 # matched finite-basis regressions (R1 script 07)
 dat=cbind(d[-(1:8),],as.data.frame(cb[-(1:8),])); names(dat)[(ncol(dat)-8):ncol(dat)]=paste0('cb',0:8)
 rhs=paste0('period*(',paste0('cb',0:8,collapse='+'),')+sin52+cos52+sin26+cos26+ns(time_idx,df=10)+humidity_lag7+pm10_lag8+precipitation_lag7')
 for(n in c('NB','ZINB')){
 z=if(n=='NB')gam(as.formula(paste('cases~',rhs)),data=dat,family=nb(),method='ML') else zeroinfl(as.formula(paste('cases~',rhs,'|1')),data=dat,dist='negbin',control=zeroinfl.control(maxit=1000,reltol=1e-10))
 w=as.numeric(sub('^count_','',names(coef(z)))%in%paste0('periodPost:cb',0:4));stopifnot(sum(w)==5)
 pr=if(n=='NB')dnbinom(0,mu=fitted(z),size=z$family$getTheta(TRUE)) else predict(z,type='prob')[,1]
 Z[[length(Z)+1]]=cbind(data.frame(outcome=y,fit=n,converged=z$converged,aic=AIC(z),zero=mean(z$y==0),fittedzero=mean(pr)),contrast(z,w,vcov(z)))
 }
 out(bind(Z),'distribution')
 for(spec in c('base','k15','k45','k60','linear','yearFE','omitRain','recorded','proxy','half','monthly','unfiltered','adjustBlank','noPeaks','noTopReports','phase22','phase23','phaseApr','phaseJune','lag0','lag4','lag8','wash20','wash21')){
 if(NORAIN&&spec%in%c('proxy','half','monthly','unfiltered','adjustBlank'))next
 dd=d
 if(spec=='noPeaks')dd$cases[peak]=NA
 if(spec=='noTopReports')dd$cases[dd$reports>=sort(dd$reports,decreasing=T)[2]]=NA
 if(spec%in%c('wash20','wash21'))dd$cases[dd$year%in%2020:if(spec=='wash20')2020 else 2021]=NA
 ph=startsWith(spec,'phase')
 if(ph){
 br=switch(spec,phase22=2022*52+1,phase23=2023*52+19,phaseApr=2022*52+17,phaseJune=2023*52+23)
 dd$phase=factor(ifelse(dd$period=='Pre','early',ifelse(dd$calendar<br,'middle','late')),levels=c('early','middle','late'))
 }
 k=if(startsWith(spec,'k'))as.numeric(sub('k','',spec)) else 30
 time=switch(spec,linear='time_idx',yearFE='factor(year)',paste0('s(time_idx,k=',k,')'))
 env='humidity_lag7+pm10_lag8+precipitation_lag7'
 if(startsWith(spec,'lag'))env=paste0(c('humidity_','pm10_','precipitation_'),spec,collapse='+')
 if(spec=='omitRain')env='humidity_lag7+pm10_lag8'
 if(spec=='adjustBlank')env=paste0(env,'+blank')
 if(spec%in%c('recorded','proxy','half','monthly','unfiltered'))dd$precipitation_lag7=dd[[spec]]
 form=as.formula(paste0('cases~',if(ph)'phase' else 'period','*cb+sin52+cos52+sin26+cos26+',time,'+',env))
 m=gam(form,data=dd,family=nb(),method='REML',na.action=na.omit)
 nm=names(coef(m));r=residuals(m,type='pearson')
 ww=function(pre){v=as.numeric(nm%in%paste0(pre,'cbv1.l',1:5));stopifnot(sum(v)==5);v}
 weights=if(ph)list(mid_pre=ww('phasemiddle:'),late_pre=ww('phaselate:'),late_mid=ww('phaselate:')-ww('phasemiddle:')) else list(post_pre=ww('periodPost:'))
 if(spec=='base'){weights$early=ww('');weights$later=ww('')+ww('periodPost:')}
 for(L in c(0,4,12,26,52,-1)){
 V=if(L==0)vcov(m) else if(L>0)hac(m,dd,L) else {
   idx=as.integer(rownames(model.frame(m)));mu=fitted(m)
   U=model.matrix(m)*as.numeric((m$y-mu)/(1+mu/m$family$getTheta(TRUE)))
   G=rowsum(U,dd$year[idx]);ng=nrow(G)
   m$Vp%*%crossprod(G)%*%m$Vp*ng/(ng-1)
 }
 for(j in names(weights)){
 v=contrast(m,weights[[j]],V)
 if(L==-1){v$lo=exp(v$log_estimate-qt(.975,ng-1)*v$se);v$hi=exp(v$log_estimate+qt(.975,ng-1)*v$se);v$p=2*pt(-abs(v$log_estimate/v$se),ng-1)}
 D[[length(D)+1]]=cbind(outcome=y,spec=spec,comparison=j,L=L,n=nobs(m),v)
 }
 }
 kc=if(length(m$smooth))k.check(m)[1,] else rep(NA,4)
 diagrow=function(rr) c(acf1=acf(rr,plot=FALSE)$acf[2],sapply(c(12,26,52),function(t)Box.test(rr,lag=t,type='Ljung-Box')$p.value))
 add=function(mm,tag,rr,kc) data.frame(outcome=y,spec=tag,n=nobs(mm),converged=mm$converged,AIC=AIC(mm),edf=kc[2],index=kc[3],kp=kc[4],acf1=diagrow(rr)[1],LB12=diagrow(rr)[2],LB26=diagrow(rr)[3],LB52=diagrow(rr)[4])
 F[[length(F)+1]]=add(m,spec,r,kc)
 if(spec=='base'){
  z=gam(cases~period+s(time_idx,k=30)+sin52+cos52+sin26+cos26+s(avg_temp_lag3,k=6)+s(humidity_lag7,k=6)+s(pm10_lag8,k=6)+s(precipitation_lag7,k=6),data=dd,family=nb(),method='ML')
  F[[length(F)+1]]=add(z,'single',residuals(z,type='pearson'),k.check(z)[1,])
  idx=as.integer(rownames(model.frame(m)));mu=fitted(m)
  U=model.matrix(m)*as.numeric((m$y-mu)/(1+mu/m$family$getTheta(TRUE)))
  score=drop(U%*%m$Vp%*%weights$post_pre)/(1-m$hat)
  I[[y]]=data.frame(outcome=y,year=dd$year[idx],week=dd$week[idx],count=m$y,score=score,rank=rank(-abs(score)),hat=m$hat)
  # Exact refit of highest five ranked by absolute one-step influence
  for(i in idx[order(-abs(score))[1:5]]){
   a=dd;a$cases[i]=NA;z=gam(form,data=a,family=nb(),method='REML')
   C[[length(C)+1]]=cbind(outcome=y,year=a$year[i],week=a$week[i],contrast(z,weights$post_pre,hac(z,a,12)))
  }
 }
 cat(y,spec,'finished\n')
 }
 out(bind(D),'contrasts');out(bind(F),'diagnostics');out(bind(I),'influence');out(bind(C),'refits');out(bind(A),'annual')
 for(t in c(24,25,26,26.4,27,28)){
 runs=rle(d$avg_temp>t);id=rep(seq_along(runs$values),runs$lengths);ev=which(runs$values&runs$lengths>=2)
 d$hw=as.integer(id%in%ev)
 for(e in c(0,if(t==28)ev)){
 dd=d;if(e>0)dd$cases[id==e]=NA
 m=gam(cases~hw+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag7+pm10_lag8+precipitation_lag7+period,data=dd,family=nb(),method='REML')
 stopifnot(m$converged);w=as.numeric(names(coef(m))=='hw')
 for(L in c(0,4,12,26,52)){
 v=contrast(m,w,if(L==0)vcov(m) else hac(m,dd,L))
 row=cbind(outcome=y,T=t,weeks=sum(dd$hw[!is.na(dd$cases)]),episodes=length(ev)-(e>0),L=L,v)
 if(e==0)H[[length(H)+1]]=row else E[[length(E)+1]]=cbind(row,omitted=paste0(d$year[id==e][1],'W',min(d$week[id==e]),'-',max(d$week[id==e])))
 }
 }
 }
 h=bind(H);h$Holm=ave(h$p,h$outcome,h$L,FUN=function(a)p.adjust(a,'holm'))
 out(h,'thresholds');out(bind(E),'episode_omission')
}
capture.output(sessionInfo(),file='results/sessionInfo.txt')
