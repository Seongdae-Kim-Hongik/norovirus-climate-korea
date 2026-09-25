suppressPackageStartupMessages({library(mgcv);library(MASS);library(dlnm);library(pscl);library(splines);library(ggplot2)})
set.seed(260923)
root<-normalizePath(file.path(dirname(gsub('~\\+~',' ',sub('^--file=', '', grep('^--file=', commandArgs(FALSE), value=TRUE)[1]))), '..'));out<-file.path(root,'results');d<-readRDS(file.path(out,'baseline_panel.rds'));d$cases<-d$raw_cases;d$capped<-pmin(d$raw_cases,322)
write<-function(x,n)write.csv(x,file.path(out,paste0(n,'.csv')),row.names=FALSE)
warns<-character();options(warn=1)
# Exposures and time are built BEFORE removing outcomes; no compression across omitted weeks.
d$phase<-factor(ifelse(d$period=='Pre','Pre',ifelse(d$year<=2021,'2020W09_2021','2022_2024')),levels=c('Pre','2020W09_2021','2022_2024'))
events<-function(x,t){r<-rle(x>t);rep(r$values&r$lengths>=2,r$lengths)}
for(t in c(24,25,26,26.4,27,28))d[[paste0('hw',gsub('\\.','_',t))]]<-as.integer(events(d$avg_temp,t))
scenario<-list(full=rep(TRUE,nrow(d)),drop_2006W25=!(d$year==2006&d$week==25),drop_2024W27=!(d$year==2024&d$week==27),drop_both_peaks=!(d$year==2006&d$week==25|d$year==2024&d$week==27),drop_windows=!(d$year==2006&d$week%in%24:26|d$year==2024&d$week%in%26:28),drop_2006=d$year!=2006,drop_2024=d$year!=2024,drop_both_years=!d$year%in%c(2006,2024))
# Descriptive concentration and circular year-unit inference.
rad<-function(w)2*pi*(w-1)/52
cm<-function(w,y){atan2(sum(y*sin(rad(w))),sum(y*cos(rad(w))))%%(2*pi)}
season<-list();annual<-list()
for(sn in names(scenario)){
 dd<-d[scenario[[sn]],]
 for(per in c('Pre','Post')){
  x<-dd[dd$period==per,];a<-aggregate(cases~week,x,mean);z<-cm(a$week,a$cases)
  season[[length(season)+1]]<-data.frame(scenario=sn,period=per,n=nrow(x),cases=sum(x$cases),peak=a$week[which.max(a$cases)],peak_mean=max(a$cases),COM=z*52/(2*pi)+1,MVL=sqrt(sum(a$cases*sin(rad(a$week)))^2+sum(a$cases*cos(rad(a$week)))^2)/sum(a$cases))
 }
 x<-dd[dd$year!=2020,];ay<-do.call(rbind,lapply(split(x,x$year),function(y)data.frame(year=y$year[1],period=as.character(y$period[1]),angle=cm(y$week,y$cases),cases=sum(y$cases),peak=y$week[which.max(y$cases)])))
 distang<-function(a,b)abs(atan2(sin(a-b),cos(a-b)))
 meanang<-function(z)atan2(mean(sin(z)),mean(cos(z)))
 stat<-function(g)distang(meanang(ay$angle[g]),meanang(ay$angle[!g]))
 g<-ay$period=='Post';obs<-stat(g);perms<-replicate(9999,stat(sample(g)))
 annual[[sn]]<-data.frame(scenario=sn,n_years=nrow(ay),shift_weeks=atan2(sin(meanang(ay$angle[g])-meanang(ay$angle[!g])),cos(meanang(ay$angle[g])-meanang(ay$angle[!g])))*52/(2*pi),p=(1+sum(perms>=obs))/10000)
}
write(do.call(rbind,season),'seasonality');write(do.call(rbind,annual),'year_permutation')
write(d[d$week%in%c(25,27),c('year','week','cases','period')],'peak_week_by_year')
# Matrices computed on original continuous retained sequence. First 8 weeks of each original era omitted as in historical DLNM.
bases<-list();for(per in c('Pre','Post')){idx<-which(d$period==per);bases[[per]]<-crossbasis(d$avg_temp[idx],lag=c(0,8),argvar=list(fun='lin'),arglag=list(fun='integer'))}
dln<-list();for(sn in names(scenario))for(per in c('Pre','Post'))for(tr in c('linear','spline'))for(count in c('raw','capped322')){
 idx<-which(d$period==per);dd<-d[idx,];cb<-bases[[per]];dd$cases<-if(count=='raw')dd$raw_cases else dd$capped;dd$cases[!scenario[[sn]][idx]]<-NA
 f<-if(tr=='linear')cases~cb+sin52+cos52+sin26+cos26+time_idx+humidity_lag7+pm10_lag8+precipitation_lag7 else cases~cb+sin52+cos52+sin26+cos26+s(time_idx,k=if(per=='Post')10 else 30)+humidity_lag7+pm10_lag8+precipitation_lag7
 fit<-tryCatch(suppressWarnings(if(tr=='linear')gam(f,data=dd,family=nb(),method='ML') else gam(f,data=dd,family=nb(),method='REML')),error=function(e)NULL)
 if(is.null(fit))next
 pr<-crosspred(cb,fit,at=1,cen=0,cumul=TRUE)
 dln[[length(dln)+1]]<-data.frame(scenario=sn,period=per,trend=tr,count=count,n=nobs(fit),lag=0:8,pct=(pr$cumRRfit[1,]-1)*100,lo=(pr$cumRRlow[1,]-1)*100,hi=(pr$cumRRhigh[1,]-1)*100)
}
write(do.call(rbind,dln),'dlnm_sensitivity');cat('DLNM complete\n')
# Event risks. Capped sensitivity uses an integer ceiling of 322; legacy 321.8 fits are reproduced separately.
hw<-list();for(sn in names(scenario))for(count in c('raw','capped322'))for(tr in c('linear','spline_adjusted'))for(t in c(24,25,26,26.4,27,28)){
 dd<-d;dd$hw<-dd[[paste0('hw',gsub('\\.','_',t))]];dd$cases<-if(count=='raw')dd$raw_cases else dd$capped;dd<-dd[scenario[[sn]],]
 f<-if(tr=='linear')cases~hw+sin52+cos52+sin26+cos26+time_idx else cases~hw+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag7+pm10_lag8+precipitation_lag7+period
 m<-tryCatch(suppressWarnings(if(tr=='linear')gam(f,data=dd,family=nb(),method='ML')else gam(f,data=dd,family=nb(),method='REML')),error=function(e)NULL);if(is.null(m))next
 s<-summary(m)$p.table['hw',]
 hw[[length(hw)+1]]<-data.frame(scenario=sn,count=count,trend=tr,threshold=t,n=nrow(dd),event_weeks=sum(dd$hw),IRR=exp(s[1]),lo=exp(s[1]-1.96*s[2]),hi=exp(s[1]+1.96*s[2]),p=s[4])
}
hw<-do.call(rbind,hw);hw$p_holm<-ave(hw$p,interaction(hw$scenario,hw$count,hw$trend),FUN=function(x)p.adjust(x,'holm'));hw$p_BH<-ave(hw$p,interaction(hw$scenario,hw$count,hw$trend),FUN=function(x)p.adjust(x,'BH'));write(hw,'heatwave_sensitivity')
er<-do.call(rbind,lapply(c(24,25,26,26.4,27,28),function(t){h<-d[[paste0('hw',gsub('\\.','_',t))]];id<-cumsum(c(TRUE,diff(h)!=0));do.call(rbind,lapply(split(seq_len(nrow(d)),id),function(ix){if(!h[ix[1]])return(NULL);data.frame(threshold=t,start_year=d$year[min(ix)],start_week=d$week[min(ix)],end_year=d$year[max(ix)],end_week=d$week[max(ix)],weeks=length(ix),cases=sum(d$cases[ix]))}))}));write(er,'heatwave_events');cat('Heatwave complete\n')
# Unified likelihood-based integer NB GAM: period in BOTH null and alternative.
vars<-c('avg_temp_lag3','humidity_lag7','pm10_lag8','precipitation_lag7')
f0<-as.formula(paste('cases~period+s(time_idx,k=30)+sin52+cos52+sin26+cos26+',paste(sprintf('s(%s,k=6)',vars),collapse='+')))
m0<-gam(f0,data=d,family=nb(),method='ML');saveRDS(m0,file.path(out,'main_gam.rds'))
ints<-list();for(v in vars[1:3]){
 rhs<-paste(sapply(vars,function(x)if(x==v)sprintf('s(%s,by=period,k=6)',x)else sprintf('s(%s,k=6)',x)),collapse='+')
 m<-gam(as.formula(paste('cases~period+s(time_idx,k=30)+sin52+cos52+sin26+cos26+',rhs)),data=d,family=nb(),method='ML')
 a<-anova(m0,m,test='Chisq');ints[[v]]<-data.frame(variable=v,AIC_null=AIC(m0),AIC_alt=AIC(m),delta_AIC=AIC(m)-AIC(m0),p_approx=a[2,ncol(a)])
 saveRDS(m,file.path(out,paste0('interaction_',v,'.rds')))
}
write(do.call(rbind,ints),'interaction_tests');write(data.frame(term=rownames(summary(m0)$s.table),summary(m0)$s.table,check.names=FALSE),'main_smooth_tests')
write(data.frame(term=colnames(concurvity(m0)),t(concurvity(m0))),'concurvity')
corr<-cor(d[,vars],method='spearman');write(data.frame(variable=rownames(corr),corr),'correlation')
vif<-sapply(vars,function(v)1/(1-summary(lm(reformulate(setdiff(vars,v),v),d))$r.squared));write(data.frame(variable=vars,VIF=vif),'vif')
rr<-residuals(m0,type='pearson');write(data.frame(lag=c(12,26,52),p=sapply(c(12,26,52),function(l)Box.test(rr,lag=l,type='Ljung-Box')$p.value)),'residual_tests')
# Direct era contrast of linear DL lag sums, shared controls and phase sensitivity.
cb<-crossbasis(d$avg_temp,lag=c(0,8),argvar=list(fun='lin'),arglag=list(fun='integer'))
cu<-list();for(sn in c('full','drop_both_peaks','drop_windows'))for(tr in c('linear','spline')){
 dd<-d;dd$cases[!scenario[[sn]]]<-NA
 f<-if(tr=='linear')cases~period*cb+sin52+cos52+sin26+cos26+time_idx+humidity_lag7+pm10_lag8+precipitation_lag7 else cases~period*cb+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag7+pm10_lag8+precipitation_lag7
 m<-if(tr=='linear')gam(f,data=dd,family=nb(),method='ML')else gam(f,data=dd,family=nb(),method='REML')
 cn<-names(coef(m));ids<-grep('periodPost:cb',cn);ids<-ids[1:5];w<-rep(0,length(cn));w[ids]<-1;b<-sum(w*coef(m));se<-sqrt(drop(t(w)%*%vcov(m)%*%w));cu[[length(cu)+1]]<-data.frame(scenario=sn,trend=tr,ratio=exp(b),lo=exp(b-1.96*se),hi=exp(b+1.96*se),p=2*pnorm(-abs(b/se)))
}
write(do.call(rbind,cu),'era_cumulative_contrast')
ph<-list();for(p in levels(d$phase)){
 ix<-which(d$phase==p);dd<-d[ix,]; cb<-crossbasis(dd$avg_temp,lag=c(0,8),argvar=list(fun='lin'),arglag=list(fun='integer'))
 m<-gam(cases~cb+sin52+cos52+sin26+cos26+s(time_idx,k=if(p=='Pre')30 else 6)+humidity_lag7+pm10_lag8+precipitation_lag7,data=dd,family=nb(),method='REML');pr<-crosspred(cb,m,at=1,cen=0,cumul=TRUE)
 ph[[p]]<-data.frame(phase=p,n=nobs(m),pct=(pr$cumRRfit[1,5]-1)*100,lo=(pr$cumRRlow[1,5]-1)*100,hi=(pr$cumRRhigh[1,5]-1)*100)
};write(do.call(rbind,ph),'phase_dlnm')
# NB vs ZINB with identical finite-dimensional predictors and integer outcome.
fz<-cases~avg_temp_lag3+humidity_lag7+pm10_lag8+precipitation_lag7+period+sin52+cos52+sin26+cos26+ns(time_idx,df=10)
nbm<-gam(fz,data=d,family=nb(),method='ML');zm<-zeroinfl(as.formula(paste(paste(deparse(fz),collapse=' '),'|1')),data=d,dist='negbin',control=zeroinfl.control(maxit=500))
zero<-data.frame(model=c('NB linear basis','ZINB linear basis','NB GAM primary'),AIC=c(AIC(nbm),AIC(zm),AIC(m0)),observed_zero=mean(d$cases==0),predicted_zero=c(mean(dnbinom(0,mu=fitted(nbm),size=nbm$family$getTheta(TRUE))),mean(predict(zm,type='prob')[,1]),mean(dnbinom(0,mu=fitted(m0),size=m0$family$getTheta(TRUE)))))
write(zero,'zero_inflation');saveRDS(zm,file.path(out,'zinb.rds'))
writeLines(capture.output(sessionInfo()),file.path(out,'revision_sessionInfo.txt'));cat('COMPLETE\n')
