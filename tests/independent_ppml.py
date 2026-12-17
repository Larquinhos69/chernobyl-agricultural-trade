# Independent numerical verification; requires numpy, pandas and scipy.
import pandas as pd,numpy as np
from scipy.sparse import csr_matrix,hstack
from scipy.sparse.linalg import spsolve
p=pd.read_csv('data/analysis_dataset.csv').sort_values(['country','product_name','year']).reset_index(drop=True)
p['cp']=p.country+'|'+p.product_name;p['ct']=p.country+'|'+p.year.astype(str);p['lag']=p.groupby('cp').production_qty.shift().pipe(np.log1p)
p['b']=p.uptake_dummy*p.post_1987
for k, v in [('media','nuclear_share_words'),('fear','fear_index_a_per10k'),('unc','uncertainty_a_per10k')]:
 p[k]=p.groupby('country')[v].transform(lambda x:(x-x.mean())/x.std());p[k+'_log']=p.groupby('country')[v].transform(lambda x:(np.log1p(x)-np.log1p(x).mean())/np.log1p(x).std()) if k=='media' else p[k]

for k in ['media','media_log','fear','unc','ln_rad_z']:p[k]=p[k]*p.b
p=p.rename(columns={'ln_rad_z':'rad'})
# full rank FE design: all cp and all but first year per country ct

def fit(cols):
 d=p.dropna(subset=cols);n=len(d); y=d.import_qty.to_numpy(); cp=pd.Categorical(d.cp).codes; ct=pd.Categorical(d.ct).codes; drop=d.groupby('country').year.transform('min').eq(d.year).to_numpy(); cpN=len(set(cp));ctN=len(set(ct)); ct_keep=np.unique(ct[~drop]); lookup={v:i for i,v in enumerate(ct_keep)};cti=np.array([lookup.get(v,0) for v in ct]);fe1=csr_matrix((np.ones(n),(np.arange(n),cp)),shape=(n,cpN));fe2=csr_matrix((np.ones((~drop).sum()),(np.where(~drop)[0],cti[~drop])),shape=(n,len(ct_keep)));X=hstack([csr_matrix(d[cols].to_numpy()),fe1,fe2],format='csr');b=np.zeros(X.shape[1]);b[len(cols):len(cols)+cpN]=np.log(d.groupby('cp',sort=True).import_qty.mean().to_numpy()+1)
 for it in range(100):
  eta=X@b;mu=np.exp(eta);score=X.T@(y-mu);H=(X.T@X.multiply(mu[:,None])).tocsc();step=spsolve(H,score);ll=np.sum(y*eta-mu);alpha=1
  while alpha>1e-8:
   e=X@(b+alpha*step);new=np.sum(y*e-np.exp(np.clip(e,-700,700)))
   if new>=ll-1e-5:break
   alpha*=0.5
  b+=alpha*step
  if np.max(np.abs(alpha*step))<1e-8:break
 # sandwich; fixest default small sample adjustment (FE nested cp; country-year nonnested, excluding intercept)
 H=(X.T@X.multiply(np.exp(X@b)[:,None])).tocsc(); Z=spsolve(H,np.eye(X.shape[1])[:,:len(cols)]); scores=np.asarray(X@Z).reshape(n,len(cols))*(y-np.exp(X@b))[:,None]; G=np.zeros((cpN,len(cols)));np.add.at(G,cp,scores);se=np.sqrt(np.sum(G**2,axis=0)*cpN/(cpN-1)*(n-1)/(n-(len(cols)+ctN)))
 if np.max(np.abs(score)) > 1.0: raise RuntimeError("Poisson score did not converge")
 return b[:len(cols)],se

# Independent verification of the ten published models (not the original R output).
from pathlib import Path
models = {
    "t1_1": ["b"], "t1_2": ["b", "rad"], "t1_3": ["b", "media_log"],
    "t1_4": ["b", "rad", "media_log"], "t1_5": ["b", "rad", "media_log", "lag"],
    "t2_1": ["b", "fear"], "t2_2": ["b", "unc"], "t2_3": ["b", "fear", "unc"],
    "t2_4": ["b", "fear", "unc", "rad"], "t2_5": ["b", "fear", "unc", "rad", "lag"]
}
terms = {"b": "treat_hm:Post87", "rad": "treat_hm:Post87:ln_rad",
         "media_log": "treat_hm:Post87:media_z", "fear": "treat_hm:Post87:fear_z",
         "unc": "treat_hm:Post87:unc_z", "lag": "ln_prod_lag1"}
results = []
for name, cols in models.items():
    beta, se = fit(cols)
    for col, b, s in zip(cols, beta, se):
        results.append({"model": name, "term": terms[col], "estimate": b,
                        "std_error": s, "nobs": len(p.dropna(subset=cols))})
reference = pd.read_csv("reference/reported_results.csv")
check = reference.merge(pd.DataFrame(results), on=["model", "term"], validate="one_to_one")
check["coefficient_difference"] = check.estimate - check.reported_estimate
check["se_difference"] = check.std_error - check.reported_se
check["pass"] = ((check.coefficient_difference.abs() <= check.tolerance) &
                 (check.se_difference.abs() <= 0.00015) & (check.nobs == check.reported_nobs))
check.to_csv("reference/independent_check.csv", index=False)
assert check["pass"].all(), check.loc[~check["pass"]]
print(f"{len(check)} coefficients and standard errors matched within tolerance.")
# Event-study estimates with the omitted 1985 reference year.
years = [year for year in range(1984, 1996) if year != 1985]
cols = []
for year in years:
    col = f"year_{year}"
    p[col] = (p.year == year) * p.uptake_dummy
    cols.append(col)
beta, se = fit(cols)
es = pd.DataFrame({"year": years, "estimate": beta, "std_error": se})
es = pd.concat([es, pd.DataFrame({"year": [1985], "estimate": [0.0], "std_error": [0.0]})]).sort_values("year")
es.to_csv("reference/independent_event_study.csv", index=False)
print(es.to_string(index=False))
