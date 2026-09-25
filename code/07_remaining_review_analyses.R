suppressPackageStartupMessages({library(mgcv);library(dlnm);library(pscl);library(splines);library(sandwich)})
f<-gsub('~\\+~',' ',sub('^--file=','',grep('^--file=',commandArgs(FALSE),value=TRUE)[1]));root<-normalizePath(file.path(dirname(f),'..'));out<-file.path(root,'results');d<-readRDS(file.path(out,'baseline_panel.rds'));d$cases<-d$raw_cases
cb<-crossbasis(d$avg_temp,lag=8,argvar=list(fun='lin'),arglag=list(fun='integer'))
# Hold outcome, temperature lag basis and time adjustment fixed; vary the confounder lag assignments.
rows<-list();for(l in c(-1,0,1,2,3,4,8)){
 lagh<-if(l<0)7 else l;lagp<-if(l<0)8 else l;lagr<-if(l<0)7 else l
 f<-as.formula(paste0('cases~period*cb+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag',lagh,'+pm10_lag',lagp,'+precipitation_lag',lagr))
 m<-gam(f,data=d,family=nb(),method='REML');ids<-match(paste0('periodPost:cbv1.l',1:5),names(coef(m)));stopifnot(!anyNA(ids));w<-numeric(length(coef(m)));w[ids]<-1;b<-sum(w*coef(m));se<-sqrt(drop(t(w)%*%vcov(m)%*%w))
 rows[[length(rows)+1]]<-data.frame(confounder_lags=if(l<0)'7_8_7'else paste(rep(l,3),collapse='_'),ratio=exp(b),lo=exp(b-1.96*se),hi=exp(b+1.96*se),p=2*pnorm(-abs(b/se)),n=nobs(m),converged=m$converged)
}
write.csv(do.call(rbind,rows),file.path(out,'review_lag_sensitivity.csv'),row.names=FALSE);cat('LAG COMPLETE\n')
# Matched finite-basis models: same count predictors and an intercept-only inflation model.
DD<-d[complete.cases(cb),];CB<-cb[complete.cases(cb),];colnames(CB)<-paste0('cb',0:8);DD<-cbind(DD,CB);terms<-paste(colnames(CB),collapse='+');rhs<-paste0('period*(',terms,')+sin52+cos52+sin26+cos26+ns(time_idx,df=10)+humidity_lag7+pm10_lag8+precipitation_lag7')
f<-as.formula(paste('cases~',rhs));nbfit<-gam(f,data=DD,family=nb(),method='ML');zf<-as.formula(paste('cases~',rhs,'|1'));zfit<-zeroinfl(zf,data=DD,dist='negbin',control=zeroinfl.control(maxit=1000,reltol=1e-10));saveRDS(zfit,file.path(out,'review_zinb_dlnm.rds'))
get<-function(m,name){b<-if(name=='ZINB')coef(m,model='count')else coef(m);V<-if(name=='ZINB')vcov(m)[paste0('count_',names(b)),paste0('count_',names(b))]else vcov(m);ids<-match(paste0('periodPost:cb',0:4),names(b));stopifnot(!anyNA(ids));w<-numeric(length(b));w[ids]<-1;v<-sum(w*b);se<-sqrt(drop(t(w)%*%V%*%w));data.frame(model=name,ratio=exp(v),lo=exp(v-1.96*se),hi=exp(v+1.96*se),p=2*pnorm(-abs(v/se)),AIC=AIC(m),converged=if(name=='ZINB')m$converged else m$converged)}
res<-rbind(get(nbfit,'NB'),get(zfit,'ZINB'));write.csv(res,file.path(out,'review_zinb_contrast.csv'),row.names=FALSE)
# HAC for ZINB score contributions over adjacent source weeks, Bartlett lag 12.
V<-NeweyWest(zfit,lag=12,prewhite=FALSE,adjust=TRUE);b<-coef(zfit);ids<-match(paste0('count_periodPost:cb',0:4),names(b));stopifnot(!anyNA(ids));w<-numeric(length(b));w[ids]<-1;v<-sum(w*b);se<-sqrt(drop(t(w)%*%V%*%w));hac<-data.frame(model='ZINB HAC Bartlett lag12',ratio=exp(v),lo=exp(v-1.96*se),hi=exp(v+1.96*se),p=2*pnorm(-abs(v/se)));write.csv(hac,file.path(out,'review_hac_contrast.csv'),row.names=FALSE);print(res);print(hac);cat('COMPLETE\n')
